import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'customer_screen.dart';
import 'order_type_screen.dart';
import 'delivery_type_screen.dart';
import 'journey_claims_type_screen.dart';
import 'visit_list_screen.dart';
import 'login_screen.dart';
import 'dealer_collection_list_screen.dart';
import 'dealer_stock_status_screen.dart';
import 'leave_screen.dart';
import 'attendance_type_screen.dart';
import 'route_plan_screen.dart';
import 'analytics_dashboard_screen.dart';

class DashboardScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final List<Map<String, dynamic>> menus;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.business,
    this.menus = const [],
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _version = info.version;
    });
  }

  /// Returns the list of menu items that are allowed for the user's role.
  List<Map<String, dynamic>> get _allowedMenuItems {
    // Build a set of allowed menu names from the server data
    final allowedNames = widget.menus
        .map((m) => (m['menu_name'] as String?)?.trim().toLowerCase())
        .where((n) => n != null)
        .cast<String>()
        .toSet();

    // Define all possible dashboard items with their metadata
    final allItems = <Map<String, dynamic>>[
      {
        'name': 'Dashboard',
        'subtitle': 'Business analytics & insights',
        'icon': Icons.analytics_outlined,
        'color': const Color(0xFF6366F1),
        'onTap': () => Get.to(
          () => AnalyticsDashboardScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Customer Enlistment',
        'subtitle': 'Manage buyer records',
        'icon': Icons.people_alt_outlined,
        'color': const Color(0xFF4E5C71),
        'onTap': () => Get.to(
          () => CustomerScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Order',
        'subtitle': 'Create quick orders',
        'icon': Icons.shopping_cart_checkout_outlined,
        'color': const Color(0xFF00649A),
        'onTap': () => Get.to(
          () => OrderTypeScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
            menus: widget.menus,
          ),
        ),
      },
      {
        'name': 'Route Plan',
        'subtitle': 'Manage delivery routes',
        'icon': Icons.route_outlined,
        'color': const Color(0xFF00649A),
        'onTap': () => Get.to(
          () => RoutePlanScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Visit',
        'subtitle': 'Customer visits',
        'icon': Icons.location_on_outlined,
        'color': const Color(0xFF4CAF50),
        'onTap': () => Get.to(
          () => VisitListScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Journey & Claims',
        'subtitle': 'Expense & journey logs',
        'icon': Icons.alt_route_outlined,
        'color': const Color(0xFF7C4DFF),
        'onTap': () => Get.to(
          () => JourneyClaimsTypeScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Deliveries',
        'subtitle': 'Dealer & Retail',
        'icon': Icons.local_shipping_outlined,
        'color': const Color(0xFF00649A),
        'onTap': () => Get.to(
          () => DeliveryTypeScreen(
            businessId: widget.business['id'],
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Collection',
        'subtitle': 'Dealer payments & receipts',
        'icon': Icons.payments_outlined,
        'color': const Color(0xFF6366F1),
        'onTap': () => Get.to(
          () => DealerCollectionListScreen(
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Dealer Stock',
        'subtitle': 'Check dealer inventory',
        'icon': Icons.inventory_2_outlined,
        'color': const Color(0xFF515C70),
        'onTap': () => Get.to(
          () => DealerStockStatusScreen(
            user: widget.user,
            business: widget.business,
          ),
        ),
      },
      {
        'name': 'Leave',
        'subtitle': 'Apply & manage leave',
        'icon': Icons.event_available_outlined,
        'color': const Color(0xFFE07A5F),
        'onTap': () => Get.to(
          () => LeaveScreen(user: widget.user, business: widget.business),
        ),
      },
      {
        'name': 'Attendance',
        'subtitle': 'Mark check-in',
        'icon': Icons.fingerprint_outlined,
        'color': const Color(0xFF2A9D8F),
        'onTap': () => Get.to(
          () => AttendanceTypeScreen(
            user: widget.user,
            business: widget.business,
            businessId: widget.business['id'],
          ),
        ),
      },
    ];

    return allItems
        .where(
          (item) =>
              allowedNames.contains((item['name'] as String).toLowerCase()),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    final businessName =
        widget.business['name']?.toString().trim() ?? 'Molla Salt';
    final allowedItems = _allowedMenuItems;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
              child: Row(
                children: [
                  Container(
                    height: 42,
                    width: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8E3FB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.apartment_outlined,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          businessName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              'Signed in as ${widget.user['name']}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: subtitleColor,
                              ),
                            ),
                            if (_version.isNotEmpty)
                              Text(
                                ' v$_version',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: subtitleColor,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout_rounded, color: primaryColor),
                    onPressed: () {
                      Get.off(() => const LoginScreen());
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  children: allowedItems.map((item) {
                    return _buildDashboardItem(
                      context,
                      title: item['name'] as String,
                      subtitle: item['subtitle'] as String,
                      icon: item['icon'] as IconData,
                      color: item['color'] as Color,
                      surfaceColor: surfaceColor,
                      onTap: item['onTap'] as VoidCallback,
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardItem(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color surfaceColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              Column(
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
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF5F5F61),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
