import 'package:flutter/material.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';

import '../utils/snackbar_helper.dart';

class LeaveApplyScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const LeaveApplyScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<LeaveApplyScreen> createState() => _LeaveApplyScreenState();
}

class _LeaveApplyScreenState extends State<LeaveApplyScreen> {
  List<Map<String, dynamic>> _leaveCodes = [];
  String? _selectedLeaveCode;
  DateTime _fromDate = DateTime.now();
  DateTime _toDate = DateTime.now();
  final TextEditingController _daysController = TextEditingController(
    text: '1',
  );
  final TextEditingController _purposeController = TextEditingController();
  bool _isLoading = true;
  bool _submitting = false;
  bool _daysManuallyEdited = false;

  int get _businessId {
    final id = widget.business['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '') ?? AppConfig.zidMollaSalt;
  }

  @override
  void initState() {
    super.initState();
    _loadLeaveCodes();
  }

  @override
  void dispose() {
    _daysController.dispose();
    _purposeController.dispose();
    super.dispose();
  }

  Future<void> _loadLeaveCodes() async {
    setState(() => _isLoading = true);
    final codes = await DbHelper.getLeaveCodes(_businessId);
    setState(() {
      _leaveCodes = codes;
      if (codes.isNotEmpty) {
        _selectedLeaveCode = codes.first['code']?.toString();
      }
      _isLoading = false;
    });
  }

  String _formatDate(DateTime date) => date.toIso8601String().split('T')[0];

  int _calculateDays() {
    return _toDate.difference(_fromDate).inDays + 1;
  }

  void _updateDaysFromDates() {
    if (!_daysManuallyEdited) {
      final days = _calculateDays();
      _daysController.text = days > 0 ? days.toString() : '1';
    }
  }

  Future<void> _selectDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _fromDate : _toDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;

    setState(() {
      if (isFrom) {
        _fromDate = picked;
        if (_toDate.isBefore(_fromDate)) {
          _toDate = _fromDate;
        }
      } else {
        _toDate = picked;
        if (_toDate.isBefore(_fromDate)) {
          _fromDate = _toDate;
        }
      }
      _updateDaysFromDates();
    });
  }

  Future<void> _submitLeave() async {
    if (_selectedLeaveCode == null || _selectedLeaveCode!.isEmpty) {
      SnackBarHelper.showWarning('Please select a leave code.');
      return;
    }

    if (_toDate.isBefore(_fromDate)) {
      SnackBarHelper.showWarning('To Date cannot be before From Date.');
      return;
    }

    final days = double.tryParse(_daysController.text);
    if (days == null || days <= 0) {
      SnackBarHelper.showWarning('Please enter valid days requested.');
      return;
    }

    if (_purposeController.text.trim().isEmpty) {
      SnackBarHelper.showWarning('Please enter the purpose of leave.');
      return;
    }

    setState(() => _submitting = true);

    final payload = {
      'xdatefromreq': _formatDate(_fromDate),
      'xdatetoreq': _formatDate(_toDate),
      'xcodeleave': _selectedLeaveCode,
      'xdaysreq': days,
      'xpurpose': _purposeController.text.trim(),
      'xemail': widget.user['email'] ?? '',
      'zid': _businessId,
    };

    final success = await DbHelper.submitLeaveApplication(payload);

    setState(() => _submitting = false);

    if (success && mounted) {
      _showSuccessDialog(days);
    } else if (mounted) {
      SnackBarHelper.showError(
        'Failed to submit leave application. Please try again.',
      );
    }
  }

  void _showSuccessDialog(double days) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              SizedBox(width: 10),
              Text(
                'Leave Submitted',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your leave application for ${days.toStringAsFixed(days == days.roundToDouble() ? 0 : 2)} day(s) has been submitted.',
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 12),
              Text(
                'Leave Code: $_selectedLeaveCode',
                style: const TextStyle(fontSize: 13),
              ),
              Text(
                'From: ${_formatDate(_fromDate)}',
                style: const TextStyle(fontSize: 13),
              ),
              Text(
                'To: ${_formatDate(_toDate)}',
                style: const TextStyle(fontSize: 13),
              ),
              const Text(
                'Status: 1-Open',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text(
                'Back to List',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF6366F1),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _resetForm();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF545F73),
                foregroundColor: Colors.white,
              ),
              child: const Text('New Application'),
            ),
          ],
        );
      },
    );
  }

  void _resetForm() {
    setState(() {
      _fromDate = DateTime.now();
      _toDate = DateTime.now();
      _daysManuallyEdited = false;
      _daysController.text = '1';
      _purposeController.clear();
      if (_leaveCodes.isNotEmpty) {
        _selectedLeaveCode = _leaveCodes.first['code']?.toString();
      }
    });
  }

  Widget _buildDateField({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_outlined, color: Color(0xFF545F73)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF5F5F61),
                    ),
                  ),
                  Text(
                    _formatDate(date),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF323235),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.edit_outlined, color: Color(0xFF545F73), size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Apply Leave',
                elevation: 0.5,
        leadingIconColor: primaryColor,
        titleStyle: const TextStyle(
          color: titleColor,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'LEAVE DETAILS',
                              style: TextStyle(
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildDateField(
                              label: 'From Date',
                              date: _fromDate,
                              onTap: () => _selectDate(isFrom: true),
                            ),
                            const SizedBox(height: 16),
                            _buildDateField(
                              label: 'To Date',
                              date: _toDate,
                              onTap: () => _selectDate(isFrom: false),
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              initialValue:
                                  _leaveCodes.any(
                                    (c) => c['code'] == _selectedLeaveCode,
                                  )
                                  ? _selectedLeaveCode
                                  : null,
                              decoration: InputDecoration(
                                labelText: 'Leave Code',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: const Icon(
                                  Icons.event_available_outlined,
                                  color: primaryColor,
                                ),
                              ),
                              items: _leaveCodes.isEmpty
                                  ? [
                                      const DropdownMenuItem(
                                        value: null,
                                        enabled: false,
                                        child: Text('No leave codes available'),
                                      ),
                                    ]
                                  : _leaveCodes.map((code) {
                                      final value =
                                          code['code']?.toString() ?? '';
                                      return DropdownMenuItem(
                                        value: value,
                                        child: Text(value),
                                      );
                                    }).toList(),
                              onChanged: _leaveCodes.isEmpty
                                  ? null
                                  : (value) => setState(
                                      () => _selectedLeaveCode = value,
                                    ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _daysController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: 'Days Requested',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: const Icon(
                                  Icons.timelapse_outlined,
                                  color: primaryColor,
                                ),
                              ),
                              onChanged: (_) => _daysManuallyEdited = true,
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _purposeController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: 'Purpose',
                                alignLabelWithHint: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.only(bottom: 48),
                                  child: Icon(
                                    Icons.notes_outlined,
                                    color: primaryColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceColor,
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
                      child: ElevatedButton(
                        onPressed: _submitting || _leaveCodes.isEmpty
                            ? null
                            : _submitLeave,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _submitting
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Submit Leave Application',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
