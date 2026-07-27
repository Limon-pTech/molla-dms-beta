import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import 'config/app_config.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/common_app_bar.dart';

class LeaveSanctionDetailScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final Map<String, dynamic> application;

  const LeaveSanctionDetailScreen({
    super.key,
    required this.user,
    required this.business,
    required this.application,
  });

  @override
  State<LeaveSanctionDetailScreen> createState() => _LeaveSanctionDetailScreenState();
}

class _LeaveSanctionDetailScreenState extends State<LeaveSanctionDetailScreen> {
  bool _submitting = false;

  int get _businessId {
    final id = widget.business['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '') ?? AppConfig.zidMollaSalt;
  }

  String get _email => widget.user['email']?.toString() ?? '';

  Future<void> _processAction(String action) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          action == 'deny' ? 'Deny Leave?' : 'Approve Leave?',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          action == 'deny'
              ? 'Deny leave for ${widget.application['employee_name'] ?? widget.application['xempnum']} (${widget.application['xcodeleave']})?'
              : 'Approve leave for ${widget.application['employee_name'] ?? widget.application['xempnum']} (${widget.application['xcodeleave']})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: action == 'deny' ? Colors.red : const Color(0xFF545F73),
              foregroundColor: Colors.white,
            ),
            child: Text(action == 'deny' ? 'Deny' : 'Approve'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _submitting = true);

    final payload = {
      'zid': _businessId,
      'xdate': widget.application['xdate'],
      'xempnum': widget.application['xempnum'],
      'xcodeleave': widget.application['xcodeleave'],
      'xtrnleave': widget.application['xtrnleave'] ?? 'Consumption(-)',
      'action': action,
      'xemail': _email,
    };

    final result = await DbHelper.processLeaveSanction(payload);

    if (!mounted) return;

    setState(() => _submitting = false);

    if (result?['ok'] == true) {
      SnackBarHelper.showSuccess(
        'Leave ${result?['xstatusleave'] ?? 'updated'} successfully',
      );
      if (mounted) {
        Get.back(result: true);
      }
    } else {
      SnackBarHelper.showError(result?['error']?.toString() ?? 'Action failed');
    }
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

    final app = widget.application;
    final employeeName = app['employee_name']?.toString() ?? '';
    final empNum = app['xempnum']?.toString() ?? '-';
    final displayName = employeeName.isNotEmpty ? '$employeeName ($empNum)' : empNum;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Leave Sanction',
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                        _buildInfoRow('Employee:', displayName),
                        const SizedBox(height: 4),
                        _buildInfoRow(
                          'Leave Code:',
                          app['xcodeleave']?.toString() ?? '-',
                        ),
                        const SizedBox(height: 4),
                        _buildInfoRow(
                          'From:',
                          app['xdatefromreq']?.toString() ?? '-',
                        ),
                        const SizedBox(height: 4),
                        _buildInfoRow(
                          'To:',
                          app['xdatetoreq']?.toString() ?? '-',
                        ),
                        const SizedBox(height: 4),
                        _buildInfoRow(
                          'Days:',
                          app['xdaysreq']?.toString() ?? '-',
                        ),
                        const SizedBox(height: 4),
                        _buildInfoRow(
                          'Status:',
                          app['xstatusleave']?.toString() ?? '-',
                        ),
                        const SizedBox(height: 4),
                        _buildInfoRow(
                          'Applied On:',
                          app['xdateapply']?.toString() ?? '-',
                        ),
                        if ((app['xrecommendedby']?.toString() ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          _buildInfoRow(
                            'Recommended by:',
                            app['xrecommendedby']?.toString() ?? '',
                          ),
                        ],
                        if ((app['xpurpose']?.toString() ?? '').isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Purpose',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            app['xpurpose'].toString(),
                            style: const TextStyle(
                              fontSize: 14,
                              color: titleColor,
                            ),
                          ),
                        ],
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
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _submitting ? null : () => _processAction('deny'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 56),
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.red,
                                ),
                              )
                            : const Text(
                                'Deny',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _submitting ? null : () => _processAction('approve'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 56),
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
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Approve',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
