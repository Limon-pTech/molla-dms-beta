import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dashboard_screen.dart';
import 'widgets/common_app_bar.dart';
import 'widgets/status_badge.dart';
import 'widgets/info_row.dart';
import 'utils/common_utils.dart';

class RoutePlanDetailScreen extends StatelessWidget {
  static const _backgroundColor = Color(0xFFFCF8F9);
  static const _surfaceColor = Color(0xFFFFFFFF);
  static const _primaryColor = Color(0xFF545F73);
  static const _titleColor = Color(0xFF323235);
  static const _subtitleColor = Color(0xFF5F5F61);

  final int businessId;
  final Map<String, dynamic> routePlan;
  final List<Map<String, dynamic>> shops;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const RoutePlanDetailScreen({
    super.key,
    required this.businessId,
    required this.routePlan,
    required this.shops,
    required this.user,
    required this.business,
  });

  void _goDashboard() {
    Get.offAll(() => DashboardScreen(user: user, business: business));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: CommonAppBar(
        title: 'Route Plan: ${routePlan['xplanno']?.toString() ?? 'Detail'}',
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Card(
              color: _surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          routePlan['xplanno']?.toString() ?? '-',
                          style: const TextStyle(
                            color: _titleColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        StatusBadge(
                          status: routePlan['xflag']?.toString() ?? 'Pending',
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      'Route Name',
                      routePlan['xroutename']?.toString() ?? '-',
                    ),
                    const SizedBox(height: 2),
                    _buildInfoRow(
                      'Representative',
                      (routePlan['xfull']?.toString() ?? '').isNotEmpty
                          ? routePlan['xfull'].toString()
                          : '-',
                    ),
                    const SizedBox(height: 2),
                    _buildInfoRow(
                      'Date',
                      routePlan['xdate'] != null
                          ? (() {
                              try {
                                return CommonUtils.formatDate(routePlan['xdate']);
                              } on Exception {
                                return routePlan['xdate']?.toString() ?? '-';
                              }
                            })()
                          : '-',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                'Shops (${shops.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _subtitleColor,
                  letterSpacing: 0.3,
                ),
              ),
            ),
            ...shops.map((shop) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 50,
                        child: Text(
                          shop['xrow']?.toString() ?? '-',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: _titleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          shop['xshopname']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _titleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          shop['xshopaddress']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 12,
                            color: _subtitleColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 110,
                        child: Text(
                          shop['xphone']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 13,
                            color: _subtitleColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00649A).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: const Color(0xFF00649A).withValues(alpha: 0.7),
                            width: 0.5,
                          ),
                        ),
                        child: Text(
                          shop['xshoptype']?.toString() ?? '-',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF00649A),
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return InfoRow(
      padding: const EdgeInsets.symmetric(vertical: 4),
      label: label,
      value: value,
      labelWidth: 110,
      spacing: 3,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
