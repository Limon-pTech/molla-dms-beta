import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dealer_delivery_detail_screen.dart';
import 'dashboard_screen.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/status_badge.dart';
import 'theme/app_colors.dart';
import 'utils/common_utils.dart';
import 'widgets/info_row.dart';

class DealerDeliveryListScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const DealerDeliveryListScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<DealerDeliveryListScreen> createState() =>
      _DealerDeliveryListScreenState();
}

class _DealerDeliveryListScreenState extends State<DealerDeliveryListScreen> {
  List<Map<String, dynamic>> _deliveries = [];
  List<Map<String, dynamic>> _filteredDeliveries = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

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

  @override
  void initState() {
    super.initState();
    _loadDeliveries();
  }

  Future<void> _loadDeliveries() async {
    setState(() => _isLoading = true);
    // Fetch dealer deliveries from both businesses (650219 - Salt, 650221 - Agro)
    final saltDeliveries = await DbHelper.getDealerDeliveries(650219);
    final agroDeliveries = await DbHelper.getDealerDeliveries(650221);
    final allDeliveries = [...saltDeliveries, ...agroDeliveries];
    // Sort by xdate descending if available
    allDeliveries.sort((a, b) {
      final aDate = a['xdate']?.toString() ?? '';
      final bDate = b['xdate']?.toString() ?? '';
      return bDate.compareTo(aDate);
    });
    setState(() {
      _deliveries = allDeliveries;
      _filteredDeliveries = allDeliveries;
      _isLoading = false;
    });
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredDeliveries = _deliveries.where((d) {
        final xordernum = (d['xordernum'] ?? '').toString().toLowerCase();
        final xdornum = (d['xdornum'] ?? '').toString().toLowerCase();
        final xcus = (d['xcus'] ?? '').toString().toLowerCase();
        final customerName = (d['customer_name'] ?? '')
            .toString()
            .toLowerCase();
        return xordernum.contains(query) ||
            xdornum.contains(query) ||
            xcus.contains(query) ||
            customerName.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _filteredDeliveries = _deliveries;
    });
  }

  Future<void> _confirmDelivery(Map<String, dynamic> delivery) async {
    final xdornum = delivery['xdornum']?.toString() ?? '';
    final xordernum = delivery['xordernum']?.toString() ?? '';
    final zid = delivery['zid'] is int
        ? delivery['zid'] as int
        : int.tryParse(delivery['zid']?.toString() ?? '') ?? 0;

    if (xdornum.isEmpty || xordernum.isEmpty || zid == 0) {
      SnackBarHelper.showError('Invalid delivery data');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delivery'),
        content: Text('Confirm delivery challan $xdornum?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00649A),
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);
    final success = await DbHelper.confirmDealerDelivery(
      zid,
      xordernum,
      xdornum,
    );
    if (!mounted) return;
    if (success) {
      SnackBarHelper.showSuccess('Delivery $xdornum confirmed successfully');
      await _loadDeliveries();
    } else {
      setState(() => _isLoading = false);
      if (!mounted) return;
      SnackBarHelper.showError('Failed to confirm delivery');
    }
  }

  String _formatDate(dynamic dateValue) {
    if (dateValue == null) return '-';
    final str = dateValue.toString();
    if (str.isEmpty) return '-';
    return str;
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
        title: 'Dealer Deliveries',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadDeliveries,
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
            // Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by challan, order or customer...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: _clearFilters,
                        )
                      : null,
                  filled: true,
                  fillColor: surfaceColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => _applyFilters(),
              ),
            ),
            // Delivery Count
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_filteredDeliveries.length}/${_deliveries.length} Deliveries',
                    style: const TextStyle(
                      color: subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // Delivery List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredDeliveries.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.local_shipping_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _deliveries.isEmpty
                                ? 'No pending dealer deliveries'
                                : 'No matching deliveries',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount: _filteredDeliveries.length,
                      itemBuilder: (context, index) {
                        final delivery = _filteredDeliveries[index];
                        final xdornum =
                            delivery['xdornum']?.toString() ?? 'Unknown';
                        final xordernum =
                            delivery['xordernum']?.toString() ?? '-';
                        final xcus = delivery['xcus']?.toString() ?? '-';
                        final customerName =
                            delivery['customer_name']?.toString() ?? '';
                        final displayCustomer = customerName.isNotEmpty
                            ? customerName
                            : xcus;
                        final xdate = _formatDate(delivery['xdate']);
                        final xstatus = (delivery['xstatus'] ?? '').toString();
                        final totalAmount = _money(delivery['total_amount']);
                        final zid = delivery['zid'] is int
                            ? delivery['zid'] as int
                            : int.tryParse(delivery['zid']?.toString() ?? '') ??
                                  0;

                        return GestureDetector(
                          onTap: () {
                            Get.to(
                              () => DealerDeliveryDetailScreen(
                                businessId: zid,
                                xdornum: xdornum,
                                xordernum: xordernum,
                                xcus: displayCustomer,
                                xdate: xdate,
                                xstatus: xstatus,
                                businessLabel: zid == AppConfig.zidMollaAgro
                                    ? 'Agro'
                                    : 'Salt',
                                totalAmount: totalAmount,
                                user: widget.user,
                                business: widget.business,
                              ),
                            );
                          },
                          child: Card(
                            margin: const EdgeInsets.only(bottom: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          xdornum,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: titleColor,
                                          ),
                                        ),
                                      ),
                                      BusinessTypeBadge(zid: zid),
                                      const SizedBox(width: 6),
                                      StatusBadge(
                                        status:
                                            xstatus.toLowerCase() == 'confirmed'
                                            ? 'Confirmed'
                                            : 'Pending',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _buildInfoRow('Order No', xordernum),
                                  const SizedBox(height: 0),
                                  _buildInfoRow('Customer', displayCustomer),
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Date',
                                    CommonUtils.formatDate(xdate),
                                  ),
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Total',
                                    '${AppConfig.getCurrencySymbol(widget.business['currency'])} $totalAmount',
                                    valueColor: AppColors.primaryDark,
                                  ),

                                  const SizedBox(height: 12),
                                  if (xstatus.toLowerCase() != 'confirmed')
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        onPressed: () =>
                                            _confirmDelivery(delivery),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF00649A,
                                          ),
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                        ),
                                        child: const Text(
                                          'Confirm Delivery',
                                          style: TextStyle(
                                            letterSpacing: 0.3,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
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
      labelWidth: 70,
      spacing: 6,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
