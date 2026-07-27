import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/gps_location_map_widget.dart';
import 'utils/common_utils.dart';
import 'widgets/info_row.dart';

class VisitDetailScreen extends StatelessWidget {
  static const _backgroundColor = Color(0xFFFCF8F9);
  static const _surfaceColor = Color(0xFFFFFFFF);
  static const _primaryColor = Color(0xFF545F73);
  static const _titleColor = Color(0xFF323235);
  static const _subtitleColor = Color(0xFF5F5F61);

  final int businessId;
  final Map<String, dynamic> visit;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const VisitDetailScreen({
    super.key,
    required this.businessId,
    required this.visit,
    required this.user,
    required this.business,
  });

  void _goDashboard() {
    Get.offAll(() => DashboardScreen(user: user, business: business));
  }

  @override
  Widget build(BuildContext context) {
    final visitBusinessId = visit['zid'] as int? ?? 0;

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: CommonAppBar(
        title: 'Visit: ${visit['xvisitnum']?.toString() ?? 'Detail'}',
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
            // Header Card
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
                          visit['xvisitnum']?.toString() ?? '-',
                          style: const TextStyle(
                            color: _titleColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        BusinessTypeBadge(zid: visitBusinessId),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildInfoRow(
                      'Customer ID',
                      visit['xcus']?.toString() ?? '-',
                    ),
                    const SizedBox(height: 2),
                    if ((visit['customer_name']?.toString() ?? '').isNotEmpty)
                      _buildInfoRow(
                        'Customer Name',
                        visit['customer_name'].toString(),
                      ),
                    const SizedBox(height: 2),
                    if ((visit['ztime']?.toString() ?? '').isNotEmpty)
                      _buildInfoRow(
                        'Time',
                        CommonUtils.formatDateTime(visit['ztime'].toString()),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Visit Reason
            if ((visit['xnote']?.toString() ?? '').isNotEmpty) ...[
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
                      const Text(
                        'Visit Reason',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: _subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          visit['xnote'].toString(),
                          style: const TextStyle(
                            color: Color(0xFF1976D2),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Visit Remarks
            if ((visit['xremarks']?.toString() ?? '').isNotEmpty) ...[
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
                      const Text(
                        'Visit Remarks',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: _subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6F3F4),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          visit['xremarks'].toString(),
                          style: const TextStyle(
                            color: _titleColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Location Card
            if (visit['xlat'] != null && visit['xlon'] != null) ...[
              Card(
                color: _surfaceColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: GpsLocationMapWidget(
                    title: 'Location',
                    latitude: (visit['xlat'] is num)
                        ? (visit['xlat'] as num).toDouble()
                        : double.tryParse(visit['xlat'].toString()),
                    longitude: (visit['xlon'] is num)
                        ? (visit['xlon'] as num).toDouble()
                        : double.tryParse(visit['xlon'].toString()),
                    isFetchingLocation: false,
                    locationStatus: 'Saved location',
                    showUpdateButton: false,
                  ),
                ),
              ),
            ],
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
