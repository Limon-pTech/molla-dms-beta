import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/common_app_bar.dart';
import 'theme/app_colors.dart';
import 'utils/common_utils.dart';
import 'widgets/info_row.dart';
import 'widgets/status_badge.dart';

class DealerDeliveryDetailScreen extends StatefulWidget {
  final int businessId;
  final String xdornum;
  final String xordernum;
  final String xcus;
  final String xdate;
  final String xstatus;
  final String businessLabel;
  final String totalAmount;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const DealerDeliveryDetailScreen({
    super.key,
    required this.businessId,
    required this.xdornum,
    required this.xordernum,
    required this.xcus,
    required this.xdate,
    required this.xstatus,
    required this.businessLabel,
    required this.totalAmount,
    required this.user,
    required this.business,
  });

  @override
  State<DealerDeliveryDetailScreen> createState() =>
      _DealerDeliveryDetailScreenState();
}

class _DealerDeliveryDetailScreenState
    extends State<DealerDeliveryDetailScreen> {
  List<Map<String, dynamic>> _details = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() => _isLoading = true);
    final details = await DbHelper.getDealerDeliveryDetails(
      widget.businessId,
      widget.xdornum,
    );
    setState(() {
      _details = details;
      _isLoading = false;
    });
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  String _money(dynamic amount) {
    final number = amount is num
        ? amount.toDouble()
        : double.tryParse(amount.toString()) ?? 0.0;
    return number.toStringAsFixed(2);
  }

  String _qty(dynamic val) {
    final number = val is num
        ? val.toDouble()
        : double.tryParse(val.toString()) ?? 0.0;
    return number.toStringAsFixed(0);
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
        title: widget.xdornum,
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadDetails,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            tooltip: 'Refresh',
          ),
        ],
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
            // Header Info Card
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Card(
                color: surfaceColor,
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
                          BusinessTypeBadge(zid: widget.businessId),
                          const SizedBox(width: 6),
                          StatusBadge(
                            status: widget.xstatus.toLowerCase() == 'confirmed'
                                ? 'Confirmed'
                                : 'Pending',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow('Order No', widget.xordernum),
                      const SizedBox(height: 1),
                      _buildInfoRow('Customer', widget.xcus),
                      const SizedBox(height: 1),
                      _buildInfoRow(
                        'Date',
                        CommonUtils.formatDate(widget.xdate),
                      ),
                      const SizedBox(height: 1),
                      _buildInfoRow(
                        'Total Amount',
                        '${AppConfig.getCurrencySymbol('')} ${widget.totalAmount}',
                        valueColor: AppColors.primaryDark,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Items Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'LINE ITEMS',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: subtitleColor,
                    ),
                  ),
                  Text(
                    '${_details.length} item(s)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
            // Detail List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _details.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No line items found',
                            style: TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      itemCount: _details.length,
                      itemBuilder: (context, index) {
                        final item = _details[index];
                        final xitem = item['xitem']?.toString() ?? '-';
                        final xdesc = item['xdesc']?.toString() ?? '-';
                        final xqty = _qty(item['xqty']);
                        final xwh = item['xwh']?.toString() ?? '-';
                        final xunitsel = item['xunitsel']?.toString() ?? '-';
                        final xrate = _money(item['xrate']);
                        final xtotamt = _money(item['xtotamt']);

                        return Card(
                          margin: const EdgeInsets.only(bottom: 15),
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
                                    Expanded(
                                      child: Text(
                                        xdesc,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                          color: titleColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _buildInfoRow('Product Code:', xitem),
                                const SizedBox(height: 1),
                                _buildInfoRow('QTY:', '$xqty $xunitsel'),
                                const SizedBox(height: 1),
                                _buildInfoRow('Delivery From:', xwh),
                                const SizedBox(height: 1),
                                _buildInfoRow('Rate:', xrate),

                                const SizedBox(height: 1),
                                _buildInfoRow(
                                  'Line Amount',
                                  '${AppConfig.getCurrencySymbol('')} $xtotamt',
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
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
      labelWidth: 100,
      spacing: 6,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
