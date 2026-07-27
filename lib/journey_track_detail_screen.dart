import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../widgets/common_app_bar.dart';
import 'dashboard_screen.dart';
import 'journey_map_screen.dart';
import '../widgets/status_badge.dart';
import '../utils/common_utils.dart';
import '../utils/snackbar_helper.dart';
import 'api/api_routes.dart';

class JourneyTrackDetailScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final Map<String, dynamic> journey;

  const JourneyTrackDetailScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    required this.journey,
  });

  @override
  State<JourneyTrackDetailScreen> createState() => _JourneyTrackDetailScreenState();
}

class _JourneyTrackDetailScreenState extends State<JourneyTrackDetailScreen> {
  bool _isStopping = false;
  bool _isRunning = true;
  String? _endAddress;
  String? _endTime;
  String? _totalDistance;
  String? _journeyTrnnum;
  String? _status;
  Timer? _locationTimer;

  @override
  void initState() {
    super.initState();
    _journeyTrnnum = widget.journey['xtrnnum']?.toString();
    final status = (widget.journey['xstr05'] ?? 'Open').toString();
    _isRunning = status.toLowerCase() == 'running';
    _status = status;
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  Future<void> _stopJourney() async {
    setState(() {
      _isStopping = true;
    });

    try {
      final position = await DbHelper.getCurrentPosition();
      if (position == null) {
        if (!mounted) return;
        setState(() {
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

      final startLat = double.tryParse((widget.journey['xstr02'] ?? '0').toString()) ?? 0;
      final startLon = double.tryParse((widget.journey['xstr01'] ?? '0').toString()) ?? 0;
      double? distanceKm;
      if (startLat != 0 && startLon != 0) {
        final distanceMeters = DbHelper.calculateDistance(
          startLat,
          startLon,
          position.latitude,
          position.longitude,
        );
        distanceKm = distanceMeters / 1000;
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
          _status = 'Done';
          _endAddress = result['xnote']?.toString() ?? address ?? 'Location: $stopLatitude, $stopLongitude';
          _endTime = result['xh102']?.toString() ?? xh102;
          _totalDistance = result['xvalue01']?.toString() ?? xvalue01;
          _isStopping = false;
        });
        _showStopSuccessDialog();
      } else {
        setState(() {
          _isStopping = false;
        });
        SnackBarHelper.showError(result['error']?.toString() ?? 'Failed to stop journey');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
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
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);

    final xtrnnum = widget.journey['xtrnnum']?.toString() ?? '-';
    final xh101 = widget.journey['xh101']?.toString() ?? '-';
    final xh102 = widget.journey['xh102']?.toString() ?? '-';
    final znote = widget.journey['znote']?.toString() ?? '-';
    final status = _status ?? (widget.journey['xstr05'] ?? 'Open').toString();
    final isRunning = _isRunning;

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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      xtrnnum,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: titleColor,
                      ),
                    ),
                  ),
                  StatusBadge(status: status),
                ],
              ),
              const SizedBox(height: 24),
              _buildInfoCard(
                title: 'Start Information',
                icon: Icons.play_circle_filled,
                iconColor: const Color(0xFF2A9D8F),
                children: [
                  _buildInfoRow('Address (Start)', znote),
                  _buildInfoRow('Starting Time', CommonUtils.formatDateTime(xh101)),
                ],
              ),
              const SizedBox(height: 16),
              if (isRunning) ...[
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
              ] else ...[
                if (_endAddress != null || _endTime != null || xh102.isNotEmpty && xh102 != '-') ...[
                  _buildInfoCard(
                    title: 'Ending Information',
                    icon: Icons.stop_circle,
                    iconColor: Colors.red.shade600,
                    children: [
                      _buildInfoRow('Address (Stop)', _endAddress ?? widget.journey['xnote']?.toString() ?? '-'),
                      _buildInfoRow('Ending Time', _endTime != null ? CommonUtils.formatDateTime(_endTime!) : CommonUtils.formatDateTime(xh102)),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (_totalDistance != null || widget.journey['xvalue01']?.toString().isNotEmpty == true) ...[
                  _buildInfoCard(
                    title: 'Total Distance',
                    icon: Icons.directions_car,
                    iconColor: const Color(0xFF545F73),
                    children: [
                      _buildInfoRow('Distance', '${_totalDistance ?? widget.journey['xvalue01']?.toString() ?? '0.00'} km'),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 24),
              SizedBox(
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Get.to(
                      () => JourneyMapScreen(
                        businessId: widget.businessId,
                        user: widget.user,
                        business: widget.business,
                        journey: widget.journey,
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
    const subtitleColor = Color(0xFF5F5F61);
    const titleColor = Color(0xFF323235);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label :',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: subtitleColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: titleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
