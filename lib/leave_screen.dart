import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'leave_list_screen.dart';
import 'leave_approval_list_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';

class LeaveScreen extends StatelessWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  static const _backgroundColor = Color(0xFFFCF8F9);
  static const _surfaceColor = Color(0xFFFFFFFF);
  static const _titleColor = Color(0xFF323235);

  const LeaveScreen({super.key, required this.user, required this.business});

  void _goDashboard() {
    Get.offAll(() => DashboardScreen(user: user, business: business));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: CommonAppBar(
        title: 'Leave',
                elevation: 0,
        leadingIconColor: const Color(0xFF545F73),
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: const Color(0xFF545F73),
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: _titleColor,
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildLeaveOption(
                context,
                title: 'Leave Apply',
                icon: Icons.event_available_outlined,
                color: const Color(0xFFE07A5F),
                onTap: () => Get.to(
                  () => LeaveListScreen(user: user, business: business),
                ),
              ),
              const SizedBox(height: 12),
              _buildLeaveOption(
                context,
                title: 'Leave Recommend',
                icon: Icons.rate_review_outlined,
                color: const Color(0xFF7C6A9F),
                onTap: () => Get.to(
                  () => LeaveApprovalListScreen(
                    user: user,
                    business: business,
                    type: LeaveApprovalType.recommend,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildLeaveOption(
                context,
                title: 'Leave Sanction',
                icon: Icons.verified_outlined,
                color: const Color(0xFF3D6B8C),
                onTap: () => Get.to(
                  () => LeaveApprovalListScreen(
                    user: user,
                    business: business,
                    type: LeaveApprovalType.sanction,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLeaveOption(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _surfaceColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF545F73)),
            ],
          ),
        ),
      ),
    );
  }
}
