import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';
import 'attendance_in_time_screen.dart';
import 'attendance_out_time_screen.dart';

class AttendanceTypeScreen extends StatelessWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const AttendanceTypeScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  void _goDashboard(BuildContext context) {
    Get.offAll(
      () => DashboardScreen(user: user, business: business),
    );
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const surfaceLowColor = Color(0xFFF6F3F4);
    const primaryColor = Color(0xFF545F73);
    const subtitleColor = Color(0xFF5F5F61);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Attendance',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: () => _goDashboard(context),
        actionsIconColor: primaryColor,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Color(0xFF323235),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'ATTENDANCE TYPE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: subtitleColor,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTypeCard(
                  context: context,
                  title: 'In Time',
                  subtitle: 'Mark your check-in attendance',
                  icon: Icons.login_outlined,
                  color: const Color(0xFF2A9D8F),
                  surfaceColor: surfaceColor,
                  surfaceLowColor: surfaceLowColor,
                  onTap: () => Get.to(
                    () => AttendanceInTimeScreen(
                      user: user,
                      business: business,
                      initialTab: 0,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildTypeCard(
                  context: context,
                  title: 'Out Time',
                  subtitle: 'Mark your check-out attendance',
                  icon: Icons.logout_outlined,
                  color: const Color(0xFF6366F1),
                  surfaceColor: surfaceColor,
                  surfaceLowColor: surfaceLowColor,
                  onTap: () => Get.to(
                    () => AttendanceOutTimeScreen(
                      user: user,
                      business: business,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color surfaceColor,
    required Color surfaceLowColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                height: 56,
                width: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF323235),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF5F5F61),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF545F73),
                size: 28,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
