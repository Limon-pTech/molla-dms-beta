import 'package:dms/utils/common_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/info_row.dart';
import '../widgets/status_badge.dart';
import 'theme/app_colors.dart';

class OrderPreviewScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> order;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const OrderPreviewScreen({
    super.key,
    required this.businessId,
    required this.order,
    required this.user,
    required this.business,
  });

  @override
  State<OrderPreviewScreen> createState() => _OrderPreviewScreenState();
}

class _OrderPreviewScreenState extends State<OrderPreviewScreen> {
  List<Map<String, dynamic>> _details = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() => _isLoading = true);
    final orderId = widget.order['id']?.toString() ?? '';
    final details = await DbHelper.getOrderItems(widget.businessId, orderId);
    if (!mounted) return;
    setState(() {
      _details = details;
      _isLoading = false;
    });
  }

  String _formatDate(dynamic value) {
    if (value == null) return '-';
    final str = value.toString();
    if (str.isEmpty) return '-';
    return str;
  }

  String _money(dynamic amount) {
    final currency = widget.business['currency']?.toString().trim();
    final symbol = AppConfig.getCurrencySymbol(currency);
    final number = amount is num
        ? amount.toDouble()
        : double.tryParse(amount.toString()) ?? 0.0;
    return '$symbol ${number.toStringAsFixed(2)}';
  }

  double get _subtotal => _details.fold<double>(0.0, (sum, item) {
    final lineTotal = double.tryParse((item['xtotamt'] ?? '0').toString()) ?? 0.0;
    return sum + lineTotal;
  });

  double get _totalCommission => _details.fold<double>(0.0, (sum, item) {
    final xcomm1 = double.tryParse((item['xcomm1'] ?? '0').toString()) ?? 0.0;
    return sum + xcomm1;
  });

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

    final orderId = (widget.order['id'] ?? '-').toString();
    final status = (widget.order['status'] ?? 'Requested').toString();
    final customerId = (widget.order['customer_id'] ?? '-').toString();
    final customerName = (widget.order['customer_name'] ?? '').toString();
    final orderDate = _formatDate(widget.order['order_date']);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Order: $orderId',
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
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          children: [
            Card(
              color: surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('Order ID', orderId),
                    const SizedBox(height: 10),
                    _buildInfoRow('Customer ID', customerId),
                    if (customerName.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _buildInfoRow('Customer Name', customerName),
                    ],
                    const SizedBox(height: 10),
                    _buildInfoRow(
                      'Order Date',
                      CommonUtils.formatDate(orderDate),
                    ),
                     const SizedBox(height: 10),
                     _buildInfoRow(
                       'Total Amount',
                       _money(widget.order['xtotamttemp'] is num ? (widget.order['xtotamttemp'] as num).toDouble() : double.tryParse((widget.order['xtotamttemp'] ?? '0').toString()) ?? 0.0),
                       valueColor: AppColors
                           .primaryDark, // Use the primary color for total amount
                     ),
                    const SizedBox(height: 12),
                    Row(children: [StatusBadge(status: status)]),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: primaryColor),
                ),
              )
            else if (_details.isEmpty)
              Card(
                color: surfaceColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'No items found',
                      style: const TextStyle(
                        color: subtitleColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(
                      'LINE ITEMS',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: subtitleColor,
                      ),
                    ),
                  ),
..._details.map((item) {
                     final itemCode = (item['xitem'] ?? '-')
                         .toString()
                         .toUpperCase();
                     final description = (item['description'] ?? '-').toString();
                     final price =
                         double.tryParse(item['xprice'].toString()) ?? 0.0;
                     final qty = double.tryParse(item['xqty'].toString()) ?? 0.0;
                     final lineTotal = _money(item['xtotamt']);
                     final vat =
                         double.tryParse(item['xvat'].toString()) ??
                         double.tryParse(item['vat'].toString()) ??
                         0.0;

                     return Card(
                       color: surfaceColor,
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
                               crossAxisAlignment: CrossAxisAlignment.start,
                               children: [
                                 Expanded(
                                   child: Text(
                                     itemCode,
                                     style: const TextStyle(
                                       fontWeight: FontWeight.w700,
                                       fontSize: 14,
                                       color: titleColor,
                                     ),
                                   ),
                                 ),
                                 Expanded(
                                   child: Column(
                                     crossAxisAlignment: CrossAxisAlignment.end,
                                     children: [
                                       Text(
                                         lineTotal,
                                         style: const TextStyle(
                                           fontWeight: FontWeight.w700,
                                           fontSize: 14,
                                           color: titleColor,
                                         ),
                                       ),
                                       const SizedBox(height: 2),
                                       Text(
                                         'Qty: $qty',
                                         style: const TextStyle(
                                           color: subtitleColor,
                                           fontSize: 12,
                                           fontWeight: FontWeight.w500,
                                         ),
                                       ),
                                     ],
                                   ),
                                 ),
                               ],
                             ),
                             const SizedBox(height: 4),
                             Text(
                               description,
                               style: const TextStyle(
                                 color: subtitleColor,
                                 fontSize: 12,
                                 fontWeight: FontWeight.w500,
                               ),
                             ),
                             const SizedBox(height: 6),
                             Row(
                               children: [
                                 Text(
                                   'Rate: ${_money(price)}'
                                   '${vat > 0 ? ' | VAT: ${_money(vat)}' : ''}',
                                   style: const TextStyle(
                                     color: subtitleColor,
                                     fontSize: 12,
                                     fontWeight: FontWeight.w500,
                                   ),
                                 ),
                               ],
                             ),
                           ],
                         ),
                       ),
                     );
                   }),
                   const SizedBox(height: 10),
                   Card(
                     color: surfaceColor,
                     shape: RoundedRectangleBorder(
                       borderRadius: BorderRadius.circular(12),
                     ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Subtotal',
                                  style: TextStyle(
                                    color: subtitleColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  _money(_subtotal),
                                  style: const TextStyle(
                                    color: titleColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            if (_totalCommission > 0) ...[
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Commission',
                                    style: TextStyle(
                                      color: subtitleColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _money(_totalCommission),
                                    style: const TextStyle(
                                      color: Color(0xFF2E7D32),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total',
                                  style: TextStyle(
                                    color: subtitleColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                 Text(
                                   _money(widget.order['xtotamttemp'] is num ? (widget.order['xtotamttemp'] as num).toDouble() : double.tryParse((widget.order['xtotamttemp'] ?? '0').toString()) ?? 0.0),
                                   style: const TextStyle(
                                     color: Color(0xFF2A78B0),
                                     fontSize: 15,
                                     fontWeight: FontWeight.w700,
                                   ),
                                 ),
                              ],
                            ),
                          ],
                        ),
                      ),
                   ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor, bool showColon = true}) {
    return InfoRow(
      label: label,
      value: value,
      labelWidth: 100,
      spacing: 8,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
      showColon: showColon,
    );
  }
}
