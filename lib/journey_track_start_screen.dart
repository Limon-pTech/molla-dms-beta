import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../widgets/common_app_bar.dart';
import 'dashboard_screen.dart';
import 'journey_map_screen.dart';
import 'api/api_routes.dart';
import '../utils/common_utils.dart';
import '../utils/snackbar_helper.dart';

class JourneyTrackStartScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const JourneyTrackStartScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<JourneyTrackStartScreen> createState() => _JourneyTrackStartScreenState();
}

class _JourneyTrackStartScreenState extends State<JourneyTrackStartScreen> {
  String _currentTime = '';
  Timer? _clockTimer;
  bool _isStarting = false;
  bool _isRunning = false;
  bool _isStopping = false;
  String? _journeyTrnnum;
  String? _startAddress;
  String? _startTime;
  String? _errorMessage;
  String? _startLatitude;
  String? _startLongitude;
  String? _endAddress;
  String? _endTime;
  String? _totalDistance;
  String? _stopLatitude;
  String? _stopLongitude;

  @override
  void initState() {
    super.initState();
    _startClock();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  void _startClock() {
    _updateTime();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateTime());
  }

  void _updateTime() {
    if (!mounted) return;
    final now = DateTime.now();
    final hour12 = now.hour == 0 ? 12 : (now.hour > 12 ? now.hour - 12 : now.hour);
    final period = now.hour >= 12 ? 'PM' : 'AM';
    final timeString =
        '${hour12.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} $period';
    if (mounted) {
      setState(() {
        _currentTime = timeString;
      });
    }
  }

  Future<void> _startJourney() async {
    setState(() {
      _isStarting = true;
      _errorMessage = null;
    });

    try {
      final position = await DbHelper.getCurrentPosition();
      if (position == null) {
        setState(() {
          _errorMessage = 'Unable to get current location. Please enable GPS.';
          _isStarting = false;
        });
        SnackBarHelper.showError('Unable to get current location. Please enable GPS.');
        return;
      }

      final longitude = position.longitude.toString();
      final latitude = position.latitude.toString();

      String? address;
      try {
        address = await DbHelper.reverseGeocode(position.latitude, position.longitude);
      } catch (e) {
        debugPrint('Reverse geocoding failed: $e');
      }

      final now = DateTime.now();
      final xh101 = CommonUtils.formatDateTime(now, use24Hour: true);

      final result = await DbHelper.startJourneyTrack(
        businessId: widget.businessId,
        xemail: widget.user['email']?.toString() ?? '',
        xstr01: longitude,
        xstr02: latitude,
        znote: address ?? 'Location: $latitude, $longitude',
        xh101: xh101,
      );

      if (!mounted) return;

      if (result['ok'] == true) {
        setState(() {
          _isRunning = true;
          _journeyTrnnum = result['xtrnnum']?.toString();
          _startTime = result['xh101']?.toString();
          _startAddress = result['znote']?.toString() ?? address ?? 'Location: $latitude, $longitude';
          _startLatitude = latitude;
          _startLongitude = longitude;
          _isStarting = false;
          _endAddress = null;
          _endTime = null;
          _totalDistance = null;
        });
        SnackBarHelper.showSuccess('Journey started: $_journeyTrnnum');
      } else {
        setState(() {
          _errorMessage = result['error']?.toString() ?? 'Failed to start journey';
          _isStarting = false;
        });
        SnackBarHelper.showError(result['error']?.toString() ?? 'Failed to start journey');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isStarting = false;
      });
      SnackBarHelper.showError('Error: $e');
    }
  }

  Future<void> _stopJourney() async {
    setState(() {
      _isStopping = true;
      _errorMessage = null;
    });

    try {
      final position = await DbHelper.getCurrentPosition();
      if (position == null) {
        setState(() {
          _errorMessage = 'Unable to get current location. Please enable GPS.';
          _isStopping = false;
        });
        SnackBarHelper.showError('Unable to get current location. Please enable GPS.');
        return;
      }

      final stopLongitude = position.longitude.toString();
      final stopLatitude = position.latitude.toString();

      String? address;
      try {
        address = await DbHelper.reverseGeocode(position.latitude, position.longitude);
      } catch (e) {
        debugPrint('Reverse geocoding failed: $e');
      }

      final now = DateTime.now();
      final xh102 = CommonUtils.formatDateTime(now, use24Hour: true);

      double? distanceKm;
      if (_startLatitude != null && _startLongitude != null) {
        final startLat = double.tryParse(_startLatitude!) ?? 0;
        final startLon = double.tryParse(_startLongitude!) ?? 0;
        if (startLat != 0 && startLon != 0) {
          final distanceMeters = DbHelper.calculateDistance(
            startLat,
            startLon,
            position.latitude,
            position.longitude,
          );
          distanceKm = distanceMeters / 1000;
        }
      }

      distanceKm ??= 0.0;

      final xvalue01 = distanceKm.toStringAsFixed(2);

      final result = await DbHelper.stopJourneyTrack(
        businessId: widget.businessId,
        xtrnnum: _journeyTrnnum ?? '',
        xemail: widget.user['email']?.toString() ?? '',
        xh102: xh102,
        xstr03: stopLongitude,
        xstr04: stopLatitude,
        xnote: address ?? 'Location: $stopLatitude, $stopLongitude',
        xvalue01: xvalue01,
      );

      if (!mounted) return;

      if (result['ok'] == true) {
        setState(() {
          _isRunning = false;
          _endAddress = result['xnote']?.toString() ?? address ?? 'Location: $stopLatitude, $stopLongitude';
          _endTime = result['xh102']?.toString() ?? xh102;
          _totalDistance = result['xvalue01']?.toString() ?? xvalue01;
          _stopLatitude = stopLatitude;
          _stopLongitude = stopLongitude;
          _isStopping = false;
        });
        _showStopSuccessDialog();
      } else {
        setState(() {
          _errorMessage = result['error']?.toString() ?? 'Failed to stop journey';
          _isStopping = false;
        });
        SnackBarHelper.showError(result['error']?.toString() ?? 'Failed to stop journey');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isStopping = false;
      });
      SnackBarHelper.showError('Error: $e');
    }
  }

  void _showStopSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 28,
              ),
              const SizedBox(width: 10),
              const Text(
                'Journey Stopped',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Text(
            'Journey stopped successfully.\nJourney No: $_journeyTrnnum',
            style: const TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'OK',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2A9D8F),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);
    const accentColor = Color(0xFF2A9D8F);

    final now = DateTime.now();
    final dayName = _getDayName(now.weekday);
    final dateStr = CommonUtils.formatDate(now);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Journey Track',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: titleColor,
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Text(
                dayName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                dateStr,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: subtitleColor,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  _currentTime.isEmpty ? '--:--:-- --' : _currentTime,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (_journeyTrnnum != null) ...[
                _buildInfoCard(
                  title: 'Start Information',
                  icon: Icons.play_circle_filled,
                  iconColor: accentColor,
                  children: [
                    _buildInfoRow('Address (Start)', _startAddress ?? '-'),
                    _buildInfoRow('Starting Time', _startTime ?? '-'),
                    _buildInfoRow('Journey No', _journeyTrnnum!),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (_isRunning) ...[
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isStopping ? null : _stopJourney,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red.shade600,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isStopping
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Stop',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
              ] else if (_endAddress != null || _endTime != null) ...[
                _buildInfoCard(
                  title: 'Ending Information',
                  icon: Icons.stop_circle,
                  iconColor: Colors.red.shade600,
                  children: [
                    _buildInfoRow('Address (Stop)', _endAddress ?? '-'),
                    _buildInfoRow('Ending Time', _endTime ?? '-'),
                    _buildInfoRow('Journey No', _journeyTrnnum ?? '-'),
                  ],
                ),
                const SizedBox(height: 16),
                _buildInfoCard(
                  title: 'Total Distance',
                  icon: Icons.directions_car,
                  iconColor: const Color(0xFF545F73),
                  children: [
                    _buildInfoRow('Distance', '${_totalDistance ?? '0.00'} km'),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final journeyData = <String, dynamic>{
                        'xtrnnum': _journeyTrnnum,
                        'xstr01': _startLongitude,
                        'xstr02': _startLatitude,
                        'xstr03': _stopLongitude,
                        'xstr04': _stopLatitude,
                        'znote': _startAddress,
                        'xnote': _endAddress,
                        'xvalue01': _totalDistance,
                        'xh101': _startTime,
                        'xh102': _endTime,
                        'xstr05': 'Done',
                      };
                      Get.to(
                        () => JourneyMapScreen(
                          businessId: widget.businessId,
                          user: widget.user,
                          business: widget.business,
                          journey: journeyData,
                        ),
                      );
                    },
                    icon: const Icon(Icons.map_outlined),
                    label: const Text(
                      'View Map',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF545F73),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _isRunning = false;
                        _journeyTrnnum = null;
                        _startAddress = null;
                        _startTime = null;
                        _startLatitude = null;
                        _startLongitude = null;
                        _endAddress = null;
                        _endTime = null;
                        _totalDistance = null;
                        _stopLatitude = null;
                        _stopLongitude = null;
                        _errorMessage = null;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Start New Journey',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ] else if (_journeyTrnnum == null) ...[
                if (_errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                SizedBox(
                  height: 120,
                  child: Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: InkWell(
                      onTap: _isStarting ? null : _startJourney,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: [
                            Container(
                              height: 48,
                              width: 48,
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.play_arrow_rounded,
                                color: accentColor,
                                size: 32,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Start',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: titleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tap to start journey tracking',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_isStarting)
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: accentColor,
                                ),
                              )
                            else
                              Icon(
                                Icons.chevron_right_rounded,
                                color: primaryColor,
                                size: 28,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> children,
  }) {
    const titleColor = Color(0xFF323235);
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: iconColor, size: 28),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label :',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5F5F61),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF323235),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getDayName(int weekday) {
    switch (weekday) {
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      case 7:
        return 'Sunday';
      default:
        return '';
    }
  }
}
