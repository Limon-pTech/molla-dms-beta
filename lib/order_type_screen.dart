import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../widgets/common_app_bar.dart';
import 'order_list_screen.dart';
import 'dashboard_screen.dart';

class OrderTypeScreen extends StatelessWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final List<Map<String, dynamic>> menus;

  const OrderTypeScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    this.menus = const [],
  });

  void _goDashboard(BuildContext context) {
    Get.offAll(() => DashboardScreen(user: user, business: business));
  }

  void _navigateToOrders(BuildContext context, String salesType) {
    Get.to(
      () => OrderListScreen(
        businessId: businessId,
        user: user,
        business: business,
        salesType: salesType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const surfaceLowColor = Color(0xFFF6F3F4);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    // Build allowed menu name set from role-based menus
    final allowedMenuNames = menus
        .map((m) => (m['menu_name'] as String?)?.trim().toLowerCase())
        .where((n) => n != null)
        .cast<String>()
        .toSet();

    final showDealerSales = allowedMenuNames.contains('dealer sales');
    final showRetailSales = allowedMenuNames.contains('retail sales');

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Select Sales Type',
        elevation: 0,
        foregroundColor: primaryColor,
        showHomeButton: true,
        onHomePressed: () => _goDashboard(context),
        leadingIconColor: primaryColor,
        actionsIconColor: primaryColor,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: titleColor,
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
                  'SALES CHANNEL',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: subtitleColor,
                  ),
                ),
                const SizedBox(height: 16),
                if (showDealerSales) ...[
                  _buildTypeCard(
                    context: context,
                    title: 'Dealer Sales',
                    subtitle: 'Bulk orders for registered dealers',
                    icon: Icons.business_center_outlined,
                    color: const Color(0xFF00649A),
                    surfaceColor: surfaceColor,
                    surfaceLowColor: surfaceLowColor,
                    onTap: () => _navigateToOrders(context, 'Dealer'),
                  ),
                  const SizedBox(height: 16),
                ],
                if (showRetailSales) ...[
                  _buildTypeCard(
                    context: context,
                    title: 'Retail Sales',
                    subtitle: 'Direct sales to end customers',
                    icon: Icons.storefront_outlined,
                    color: const Color(0xFF4CAF50),
                    surfaceColor: surfaceColor,
                    surfaceLowColor: surfaceLowColor,
                    onTap: () => _navigateToOrders(context, 'Retail'),
                  ),
                ],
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
