import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';
import 'expense_claim_list_screen.dart';
import 'journey_track_screen.dart';
import 'dashboard_screen.dart';

class JourneyClaimsTypeScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const JourneyClaimsTypeScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<JourneyClaimsTypeScreen> createState() => _JourneyClaimsTypeScreenState();
}

class _JourneyClaimsTypeScreenState extends State<JourneyClaimsTypeScreen> {
  int _selectedZid = AppConfig.zidMollaSalt;

  @override
  void initState() {
    super.initState();
    _selectedZid = widget.businessId;
  }

  void _goDashboard(BuildContext context) {
    Get.offAll(
      () => DashboardScreen(
        user: widget.user,
        business: widget.business,
      ),
    );
  }

  void _onBusinessChanged(int zid) {
    setState(() {
      _selectedZid = zid;
    });
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const surfaceLowColor = Color(0xFFF6F3F4);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    final selectedBusinessLabel = _selectedZid == AppConfig.zidMollaSalt ? 'Salt' : 'Agro';

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Journey & Claims',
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
                  'JOURNEY & CLAIMS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: subtitleColor,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text(
                            'Salt',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        selected: _selectedZid == AppConfig.zidMollaSalt,
                        onSelected: (selected) {
                          if (selected) {
                            _onBusinessChanged(AppConfig.zidMollaSalt);
                          }
                        },
                        selectedColor: const Color(0xFF00649A).withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _selectedZid == AppConfig.zidMollaSalt ? const Color(0xFF00649A) : subtitleColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text(
                            'Agro',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        selected: _selectedZid == AppConfig.zidMollaAgro,
                        onSelected: (selected) {
                          if (selected) {
                            _onBusinessChanged(AppConfig.zidMollaAgro);
                          }
                        },
                        selectedColor: const Color(0xFF4CAF50).withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _selectedZid == AppConfig.zidMollaAgro ? const Color(0xFF4CAF50) : subtitleColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _selectedZid == AppConfig.zidMollaSalt
                        ? const Color(0xFF00649A).withValues(alpha: 0.08)
                        : const Color(0xFF4CAF50).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.business_outlined,
                        size: 18,
                        color: _selectedZid == AppConfig.zidMollaSalt ? const Color(0xFF00649A) : const Color(0xFF4CAF50),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Selected Business: $selectedBusinessLabel',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _selectedZid == AppConfig.zidMollaSalt ? const Color(0xFF00649A) : const Color(0xFF4CAF50),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildTypeCard(
                  context: context,
                  title: 'Expense Claim',
                  subtitle: 'Submit and track expense claims',
                  icon: Icons.receipt_long_outlined,
                  color: const Color(0xFFE07A5F),
                  surfaceColor: surfaceColor,
                  surfaceLowColor: surfaceLowColor,
                  onTap: () => Get.to(
                    () => ExpenseClaimListScreen(
                      businessId: _selectedZid,
                      user: widget.user,
                      business: widget.business,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _buildTypeCard(
                  context: context,
                  title: 'Journey Track',
                  subtitle: 'Monitor travel and journey logs',
                  icon: Icons.map_outlined,
                  color: const Color(0xFF2A9D8F),
                  surfaceColor: surfaceColor,
                  surfaceLowColor: surfaceLowColor,
                  onTap: () => Get.to(
                    () => JourneyTrackScreen(
                      businessId: _selectedZid,
                      user: widget.user,
                      business: widget.business,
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
