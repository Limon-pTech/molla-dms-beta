import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import 'theme/app_colors.dart';
import 'thermal_print_helper.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/common_app_bar.dart';
import '../utils/snackbar_helper.dart';
import 'widgets/info_row.dart';
import 'widgets/status_badge.dart';

class RetailDeliveryDetailScreen extends StatefulWidget {
  final int businessId;
  final String xcounternum;
  final String xcus;
  final String xcusCode;
  final String xdate;
  final String xstatus;
  final String xstr01;
  final String businessLabel;
  final String totalAmount;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const RetailDeliveryDetailScreen({
    super.key,
    required this.businessId,
    required this.xcounternum,
    required this.xcus,
    required this.xcusCode,
    required this.xdate,
    required this.xstatus,
    required this.xstr01,
    required this.businessLabel,
    required this.totalAmount,
    required this.user,
    required this.business,
  });

  @override
  State<RetailDeliveryDetailScreen> createState() =>
      _RetailDeliveryDetailScreenState();
}

class _RetailDeliveryDetailScreenState
    extends State<RetailDeliveryDetailScreen> {
  List<Map<String, dynamic>> _details = [];
  bool _isLoading = true;
  final Set<int> _pickedRows = {};
  bool _isPickingAll = false;
  bool _isDelivering = false;
  bool _isInvoicing = false;
  bool _isPrinting = false;
  late String _headerStatus;
  late String _headerXstr01;

  @override
  void initState() {
    super.initState();
    _headerStatus = widget.xstatus;
    _headerXstr01 = widget.xstr01;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    setState(() => _isLoading = true);
    final details = await DbHelper.getRetailDeliveryDetails(
      widget.businessId,
      widget.xcounternum,
    );
    setState(() {
      _details = details;
      _isLoading = false;
    });
  }

  Future<void> _pickAllItems() async {
    if (_details.isEmpty) return;

    setState(() => _isPickingAll = true);

    try {
      final itemsToPick = <Map<String, dynamic>>[];
      for (final item in _details) {
        final row = int.tryParse(item['xrow']?.toString() ?? '');
        if (row == null || _pickedRows.contains(row)) continue;

        final xwh = item['xwh']?.toString() ?? '';
        final xitem = item['xitem']?.toString() ?? '';
        final qty =
            (item['xqty'] is num
                    ? item['xqty']
                    : double.tryParse(item['xqty'].toString()))
                ?.toDouble() ??
            0.0;
        final value = _itemTotal(item);

        itemsToPick.add({
          'xwh': xwh,
          'xitem': xitem,
          'qty': qty,
          'value': value,
          'xdocrow': row,
        });
      }

      if (itemsToPick.isEmpty) {
        if (mounted) {
          SnackBarHelper.showInfo('All items are already picked');
        }
        return;
      }

      final errorMsg = await DbHelper.pickAllRetailItems(
        widget.businessId,
        widget.xcounternum,
        widget.xcus,
        itemsToPick,
      );

      if (!mounted) return;

      if (errorMsg == null) {
        setState(() {
          _headerXstr01 = 'Picked';
          for (final item in itemsToPick) {
            _pickedRows.add(item['xdocrow'] as int);
          }
        });
        SnackBarHelper.showSuccess('All items picked successfully');
      } else {
        SnackBarHelper.showError(errorMsg);
      }
    } finally {
      if (mounted) {
        setState(() => _isPickingAll = false);
      }
    }
  }

  Future<void> _confirmDelivery() async {
    setState(() => _isDelivering = true);

    try {
      final success = await DbHelper.confirmRetailDelivery(
        widget.businessId,
        widget.xcounternum,
      );

      if (!mounted) return;

      if (success) {
        setState(() => _headerXstr01 = 'Confirmed');
        SnackBarHelper.showSuccess('Delivery confirmed successfully');
      } else {
        SnackBarHelper.showError('Failed to confirm delivery');
      }
    } finally {
      if (mounted) {
        setState(() => _isDelivering = false);
      }
    }
  }

  Future<void> _invoiceDelivery() async {
    setState(() => _isInvoicing = true);

    try {
      final result = await DbHelper.invoiceRetailDelivery(
        widget.businessId,
        widget.xcounternum,
        widget.xcusCode,
      );

      if (!mounted) return;

      if (result != null && result['ok'] == true) {
        setState(() => _headerStatus = 'Invoiced');
        final xinvnum = result['xinvnum']?.toString() ?? '';
        SnackBarHelper.showSuccess(
          'Invoice created successfully${xinvnum.isNotEmpty ? ': $xinvnum' : ''}',
        );
      } else {
        SnackBarHelper.showError('Failed to create invoice');
      }
    } finally {
      if (mounted) {
        setState(() => _isInvoicing = false);
      }
    }
  }

  Future<void> _printInvoice() async {
    setState(() => _isPrinting = true);
    try {
      final total = double.tryParse(_computedTotal) ?? 0.0;
      await ThermalPrintHelper.showPrintPreviewDialog(
        context: context,
        businessLabel: widget.businessLabel,
        xcounternum: widget.xcounternum,
        xcus: widget.xcus,
        xdate: widget.xdate,
        items: _details,
        totalAmount: total,
      );
    } finally {
      if (mounted) {
        setState(() => _isPrinting = false);
      }
    }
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

  String get _computedTotal {
    double total = 0.0;
    for (final item in _details) {
      final amt = _itemTotal(item);
      total += amt;
    }
    return total.toStringAsFixed(2);
  }

  double _itemTotal(Map<String, dynamic> item) {
    final totalVal =
        (item['xtotamt'] is num
                ? item['xtotamt']
                : double.tryParse(item['xtotamt'].toString()))
            ?.toDouble() ??
        0.0;
    if (totalVal > 0) return totalVal;
    final qtyVal =
        (item['xqty'] is num
                ? item['xqty']
                : double.tryParse(item['xqty'].toString()))
            ?.toDouble() ??
        0.0;
    final rateVal =
        (item['xrate'] is num
                ? item['xrate']
                : double.tryParse(item['xrate'].toString()))
            ?.toDouble() ??
        0.0;
    return qtyVal * rateVal;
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
        title: widget.xcounternum,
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
                          if (_headerStatus.isNotEmpty ||
                              _headerXstr01.isNotEmpty)
                            StatusBadge(status: _headerStatus),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildInfoRow('Customer', widget.xcus),
                      const SizedBox(height: 2),
                      _buildInfoRow('Date', widget.xdate),
                      const SizedBox(height: 2),
                      _buildInfoRow(
                        'Total Amount',
                        '${AppConfig.getCurrencySymbol('')} $_computedTotal',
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
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                      color: subtitleColor,
                    ),
                  ),
                  Row(
                    children: [
                      if (_headerXstr01 == 'Picked' && _details.isNotEmpty) ...[
                        ElevatedButton.icon(
                          onPressed: _isDelivering ? null : _confirmDelivery,
                          icon: _isDelivering
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.local_shipping_outlined,
                                  size: 16,
                                ),
                          label: Text(
                            _isDelivering ? 'Processing...' : 'Deliver',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2A78B0),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (_headerXstr01 == 'Confirmed' &&
                          _headerStatus != 'Invoiced' &&
                          _details.isNotEmpty) ...[
                        ElevatedButton.icon(
                          onPressed: _isInvoicing ? null : _invoiceDelivery,
                          icon: _isInvoicing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 16,
                                ),
                          label: Text(
                            _isInvoicing ? 'Processing...' : 'Invoice',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (_headerStatus == 'Invoiced' &&
                          _details.isNotEmpty) ...[
                        ElevatedButton.icon(
                          onPressed: _isPrinting ? null : _printInvoice,
                          icon: _isPrinting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.print_outlined, size: 16),
                          label: Text(
                            _isPrinting ? 'Printing...' : 'Print',
                            style: const TextStyle(fontSize: 13),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8B5CF6),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (_headerXstr01 == 'Open' &&
                          _details.isNotEmpty) ...[
                        ElevatedButton.icon(
                          onPressed: _isPickingAll ? null : _pickAllItems,
                          icon: _isPickingAll
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 16,
                                ),
                          label: Text(
                            _isPickingAll ? 'Processing...' : 'Pick All',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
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
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount: _details.length,
                      itemBuilder: (context, index) {
                        final item = _details[index];
                        final xitem = item['xitem']?.toString() ?? '-';
                        final xdesc = item['xdesc']?.toString() ?? '-';
                        final qtyVal =
                            (item['xqty'] is num
                                    ? item['xqty']
                                    : double.tryParse(item['xqty'].toString()))
                                ?.toDouble() ??
                            0.0;
                        final rateVal =
                            (item['xrate'] is num
                                    ? item['xrate']
                                    : double.tryParse(item['xrate'].toString()))
                                ?.toDouble() ??
                            0.0;
                        final xqty = _qty(qtyVal);
                        final xunitsel = item['xunitsel']?.toString() ?? '-';
                        final xrate = _money(rateVal);
                        final xtotamt = _money(_itemTotal(item));
                        final xrow = int.tryParse(
                          item['xrow']?.toString() ?? '',
                        );
                        final isPicked =
                            (xrow != null && _pickedRows.contains(xrow)) ||
                            _headerXstr01 == 'Picked' ||
                            _headerXstr01 == 'Confirmed';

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
                                          fontSize: 14,
                                          color: titleColor,
                                        ),
                                      ),
                                    ),
                                    if (isPicked)
                                      const Align(
                                        alignment: Alignment.centerRight,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.check_circle,
                                              color: Colors.green,
                                              size: 16,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Picked',
                                              style: TextStyle(
                                                color: Colors.green,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _buildInfoRow('Product Code', xitem),
                                const SizedBox(height: 2),
                                _buildInfoRow('QTY', '$xqty $xunitsel'),
                                const SizedBox(height: 2),
                                _buildInfoRow(
                                  'Rate',
                                  '${AppConfig.getCurrencySymbol('')} $xrate',
                                ),
                                const SizedBox(height: 2),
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
      labelWidth: 90,
      spacing: 6,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
