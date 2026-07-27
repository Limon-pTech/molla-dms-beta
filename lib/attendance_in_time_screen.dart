import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/status_badge.dart';
import '../utils/snackbar_helper.dart';

class AttendanceInTimeScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final int initialTab;

  const AttendanceInTimeScreen({
    super.key,
    required this.user,
    required this.business,
    this.initialTab = 0,
  });

  @override
  State<AttendanceInTimeScreen> createState() => _AttendanceInTimeScreenState();
}

class _AttendanceInTimeScreenState extends State<AttendanceInTimeScreen> {
  static const _backgroundColor = Color(0xFFFCF8F9);
  static const _surfaceColor = Color(0xFFFFFFFF);
  static const _primaryColor = Color(0xFF545F73);
  static const _titleColor = Color(0xFF323235);
  static const _subtitleColor = Color(0xFF5F5F61);
  static const _attendanceColor = Color(0xFF6366F1);
  static const _historyColor = Color(0xFF2A9D8F);

  int _selectedTabIndex = 0;

  Map<String, dynamic>? _employeeShift;
  List<Map<String, dynamic>> _setups = [];
  Map<String, dynamic>? _matchedSetup;
  double? _currentLat;
  double? _currentLon;
  String _locationStatus = 'Fetching location...';
  String? _shiftError;
  bool _isLoadingShift = true;
  bool _isCapturingLocation = false;
  bool _submitting = false;
  DateTime _currentTime = DateTime.now();
  Timer? _timeTimer;

  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _filteredRecords = [];
  bool _isLoadingRecords = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTab;
    _currentTime = DateTime.now();
    _timeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _currentTime = DateTime.now());
    });
    if (_selectedTabIndex == 0) {
      _loadShiftData();
    } else {
      _loadRecords();
    }
  }

  @override
  void dispose() {
    _timeTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  int get _businessId {
    final id = widget.business['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '') ?? AppConfig.zidMollaSalt;
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  Future<void> _loadShiftData() async {
    setState(() => _isLoadingShift = true);
    final email = widget.user['email']?.toString() ?? '';
    final shift = await DbHelper.getEmployeeShift(
      businessId: _businessId,
      email: email,
    );
    final setups = await DbHelper.getAttendanceSetup(
      businessId: _businessId,
      email: email,
    );
    if (!mounted) return;
    setState(() {
      _employeeShift = shift;
      _shiftError = shift == null
          ? 'No shift assigned for your employee profile'
          : null;
      _setups = setups;
      _isLoadingShift = false;
    });
    await _captureLocation();
  }

  Future<void> _captureLocation() async {
    setState(() {
      _isCapturingLocation = true;
      _locationStatus = 'Fetching location...';
    });

    final position = await DbHelper.getCurrentPosition();
    if (!mounted) return;

    if (position == null) {
      setState(() {
        _isCapturingLocation = false;
        _locationStatus = 'Unable to get GPS location';
        _matchedSetup = null;
      });
      return;
    }

    final matched = _setups.isEmpty
        ? null
        : DbHelper.findMatchingAttendanceSetup(
            position.latitude,
            position.longitude,
            _setups,
          );

    setState(() {
      _currentLat = position.latitude;
      _currentLon = position.longitude;
      _matchedSetup = matched;
      _isCapturingLocation = false;
      if (_setups.isEmpty) {
        _locationStatus =
            'Location: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';
      } else if (matched != null) {
        final type = matched['setup_type'] == 'employee'
            ? 'Employee'
            : 'Location';
        final dist = (matched['distance'] as num?)?.toStringAsFixed(0) ?? '?';
        _locationStatus = '$type setup matched (${dist}m away)';
      } else {
        _locationStatus = 'Not within allowed attendance area';
      }
    });
  }

  bool get _locationRequired => _setups.isNotEmpty;

  bool get _canCheckIn {
    if (_employeeShift == null) return false;
    if (_locationRequired) {
      return _matchedSetup != null &&
          _currentLat != null &&
          _currentLon != null;
    }
    return true;
  }

  Future<void> _checkIn() async {
    if (!_canCheckIn) {
      SnackBarHelper.showError(
        _shiftError ??
            (_locationRequired && _matchedSetup == null
                ? 'You must be within the allowed attendance location.'
                : 'Unable to check in.'),
      );
      return;
    }

    setState(() => _submitting = true);

    final payload = <String, dynamic>{
      'xemail': widget.user['email'] ?? '',
      'zid': _businessId,
    };
    if (_currentLat != null && _currentLon != null) {
      payload['latitude'] = _currentLat;
      payload['longitude'] = _currentLon;
    }

    final result = await DbHelper.submitAttendanceCheckIn(payload);

    setState(() => _submitting = false);

    if (!mounted) return;

    if (result?['ok'] == true) {
      _showSuccessDialog(
        result!['xatdstat']?.toString() ?? 'Present',
        result['xintime']?.toString() ?? '',
        result['xdate']?.toString() ?? '',
        result['xshift']?.toString() ??
            _employeeShift?['xshift']?.toString() ??
            '',
      );
    } else {
      SnackBarHelper.showError(
        result?['error']?.toString() ?? 'Check-in failed. Please try again.',
      );
    }
  }

  void _showSuccessDialog(
    String status,
    String inTime,
    String date,
    String shift,
  ) {
    final isLate = status.toLowerCase() == 'late';
    final statusColor = isLate ? const Color(0xFFF59E0B) : const Color(0xFF10B981);
    final statusIcon = isLate ? Icons.schedule_rounded : Icons.check_circle_rounded;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    statusIcon,
                    color: statusColor,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Check-In Recorded',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _titleColor,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      _buildDialogRow('Status', status, isLate),
                      const SizedBox(height: 10),
                      _buildDialogRow('Date', date, false),
                      const SizedBox(height: 10),
                      _buildDialogRow('In Time', inTime, false),
                      const SizedBox(height: 10),
                      _buildDialogRow('Shift', shift, false),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      setState(() => _selectedTabIndex = 1);
                      _loadRecords();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _attendanceColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'View History',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  
  Widget _buildDialogRow(String label, String value, bool highlight) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: _subtitleColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            color: highlight ? const Color(0xFFF59E0B) : _titleColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Future<void> _loadRecords() async {
    setState(() => _isLoadingRecords = true);
    final records = await DbHelper.getAttendanceRecords(
      businessId: _businessId,
      email: widget.user['email']?.toString(),
    );
    if (!mounted) return;
    setState(() {
      _records = records;
      _filteredRecords = records;
      _isLoadingRecords = false;
    });
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredRecords = _records.where((r) {
        final shift = (r['xshift'] ?? '').toString().toLowerCase();
        final status = (r['xatdstat'] ?? '').toString().toLowerCase();
        final date = (r['xdate'] ?? '').toString().toLowerCase();
        return shift.contains(query) ||
            status.contains(query) ||
            date.contains(query);
      }).toList();
    });
  }

  void _onTabChanged(int index) {
    setState(() => _selectedTabIndex = index);
    if (index == 1 && _records.isEmpty) {
      _loadRecords();
    }
  }

  String _formatTime12(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return '-';
    final parts = timeStr.split(':');
    if (parts.length < 2) return timeStr;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = parts[1];
    final period = hour < 12 ? 'AM' : 'PM';
    final hour12 = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    return '$hour12:$minute $period';
  }

  String _formatHour12(int hour) {
    if (hour == 0) return '12';
    if (hour == 12) return '12';
    return hour > 12 ? (hour - 12).toString() : hour.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: CommonAppBar(
        title: 'In Time',
                elevation: 0,
        leadingIconColor: _primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: _primaryColor,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: _titleColor,
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(25, 12, 25, 0),
              child: Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(
                        child: Text(
                          'Attendance',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      selected: _selectedTabIndex == 0,
                      onSelected: (selected) {
                        if (selected) {
                          _onTabChanged(0);
                        }
                      },
                      selectedColor: _attendanceColor.withValues(alpha: 0.15),
                      labelStyle: TextStyle(
                        color: _selectedTabIndex == 0 ? _attendanceColor : _subtitleColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(
                          color: Color.fromARGB(255, 230, 230, 230),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(
                        child: Text(
                          'History',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      selected: _selectedTabIndex == 1,
                      onSelected: (selected) {
                        if (selected) {
                          _onTabChanged(1);
                        }
                      },
                      selectedColor: _historyColor.withValues(alpha: 0.15),
                      labelStyle: TextStyle(
                        color: _selectedTabIndex == 1 ? _historyColor : _subtitleColor,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(
                          color: Color.fromARGB(255, 230, 230, 230),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _selectedTabIndex == 0
                  ? _buildAttendanceTab()
                  : _buildHistoryTab(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceTab() {
    if (_isLoadingShift) {
      return const Center(
        child: CircularProgressIndicator(color: _primaryColor),
      );
    }

    final hour12 = _formatHour12(_currentTime.hour);
    final minute = _currentTime.minute.toString().padLeft(2, '0');
    final second = _currentTime.second.toString().padLeft(2, '0');
    final period = _currentTime.hour < 12 ? 'AM' : 'PM';
    final dateStr =
        '${_currentTime.day.toString().padLeft(2, '0')}/${_currentTime.month.toString().padLeft(2, '0')}/${_currentTime.year}';
    const dayAbbreviations = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayStr = dayAbbreviations[_currentTime.weekday - 1];

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  elevation: 0,
                  color: _surfaceColor,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'YOUR SHIFT',
                                style: TextStyle(
                                  fontSize: 11,
                                  letterSpacing: 1.2,
                                  fontWeight: FontWeight.w800,
                                  color: _subtitleColor,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (_employeeShift == null)
                                Text(
                                  _shiftError ?? 'No shift assigned',
                                  style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              else ...[
                                Text(
                                  _employeeShift!['xshift']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: _titleColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'In Time: ${_formatTime12(_employeeShift!['xdesc']?.toString())}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: _subtitleColor,
                                  ),
                                ),
                                Text(
                                  'Final In Time: ${_formatTime12(_employeeShift!['xtssch']?.toString())}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: _subtitleColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Container(
                          width: 160,
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                _attendanceColor.withValues(alpha: 0.12),
                                _attendanceColor.withValues(alpha: 0.04),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _attendanceColor.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                dayStr.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.w700,
                                  color: _attendanceColor.withValues(alpha: 0.9),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$hour12:$minute',
                                    style: const TextStyle(
                                      fontSize: 26,
                                      height: 1.0,
                                      fontWeight: FontWeight.w800,
                                      color: _titleColor,
                                      fontFeatures: [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _attendanceColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      period,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: _attendanceColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ':$second',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: _subtitleColor.withValues(alpha: 0.8),
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: _attendanceColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    dateStr,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _subtitleColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'LOCATION',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w800,
                            color: _subtitleColor,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              _matchedSetup != null ||
                                      !_locationRequired
                                  ? Icons.location_on
                                  : Icons.location_off,
                              color:
                                  _matchedSetup != null ||
                                          !_locationRequired
                                      ? const Color(0xFF10B981)
                                      : Colors.red,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _locationStatus,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color:
                                      _matchedSetup != null ||
                                              !_locationRequired
                                          ? _titleColor
                                          : Colors.red.shade700,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _isCapturingLocation
                                  ? null
                                  : _captureLocation,
                              icon: _isCapturingLocation
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.refresh,
                                      color: _primaryColor,
                                    ),
                              tooltip: 'Refresh location',
                            ),
                          ],
                        ),
                        if (_locationRequired) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Priority: Employee setup, then Location setup',
                            style: TextStyle(
                              fontSize: 12,
                              color: _subtitleColor.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: _surfaceColor,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                offset: const Offset(0, -3),
                blurRadius: 10,
              ),
            ],
          ),
          child: SafeArea(
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _submitting || !_canCheckIn
                    ? null
                    : _checkIn,
                icon: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.login),
                label: Text(
                  _submitting ? 'Checking In...' : 'Check In',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _attendanceColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                  shadowColor: _attendanceColor.withValues(alpha: 0.3),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Search by date, shift or status...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                      },
                    )
                  : null,
              filled: true,
              fillColor: _surfaceColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (_) => _applyFilters(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            '${_filteredRecords.length}/${_records.length} Today',
            style: const TextStyle(
              color: _subtitleColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: _isLoadingRecords
              ? const Center(
                  child: CircularProgressIndicator(color: _primaryColor),
                )
              : _filteredRecords.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.fingerprint_outlined,
                        size: 64,
                        color: Color(0xFFD1D5DB),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _records.isEmpty
                            ? 'No attendance for today'
                            : 'No matching records',
                        style: const TextStyle(
                          color: _subtitleColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  itemCount: _filteredRecords.length,
                  itemBuilder: (context, index) {
                    final rec = _filteredRecords[index];
                    final date = rec['xdate']?.toString() ?? '-';
                    final shift = rec['xshift']?.toString() ?? '-';
                    final inTime = rec['xintime']?.toString() ?? '-';
                    final status = rec['xatdstat']?.toString() ?? '';

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    date,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: _titleColor,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF6366F1,
                                    ).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    shift,
                                    style: const TextStyle(
                                      color: Color(0xFF6366F1),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                                if (status.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  StatusBadge(
                                    status: status,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            _buildInfoRow('In Time:', inTime),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF5F5F61),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFF323235),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
