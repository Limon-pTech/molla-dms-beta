import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'retail_delivery_detail_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/business_type_badge.dart';
import 'theme/app_colors.dart';
import 'utils/common_utils.dart';
import 'widgets/info_row.dart';
import 'widgets/status_badge.dart';

class RetailDeliveryListScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const RetailDeliveryListScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<RetailDeliveryListScreen> createState() =>
      _RetailDeliveryListScreenState();
}

class _RetailDeliveryListScreenState extends State<RetailDeliveryListScreen> {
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
    // Fetch retail deliveries from both businesses (650219 - Salt, 650221 - Agro)
    final saltDeliveries = await DbHelper.getRetailDeliveries(650219);
    final agroDeliveries = await DbHelper.getRetailDeliveries(650221);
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
        final xcounternum = (d['xcounternum'] ?? '').toString().toLowerCase();
        final xcus = (d['xcus'] ?? '').toString().toLowerCase();
        final customerName = (d['customer_name'] ?? '')
            .toString()
            .toLowerCase();
        return xcounternum.contains(query) ||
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
        title: 'Retail Deliveries',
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
                  hintText: 'Search Here...',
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
                            Icons.storefront_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _deliveries.isEmpty
                                ? 'No retail deliveries found'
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
                        final xcounternum =
                            delivery['xcounternum']?.toString() ?? 'Unknown';
                        final xcus = delivery['xcus']?.toString() ?? '-';
                        final customerName =
                            delivery['customer_name']?.toString() ?? '';
                        final displayCustomer = customerName.isNotEmpty
                            ? customerName
                            : xcus;
                        final xdate = _formatDate(delivery['xdate']);
                        final xstatus = (delivery['xstatus'] ?? '').toString();
                        final xstr01 = (delivery['xstr01'] ?? '').toString();
                        final displayStatus = xstatus.isNotEmpty
                            ? xstatus
                            : xstr01;
                        final totalAmount = _money(delivery['total_amount']);
                        final zid = delivery['zid'] is int
                            ? delivery['zid'] as int
                            : int.tryParse(delivery['zid']?.toString() ?? '') ??
                                  0;

                        return GestureDetector(
                          onTap: () async {
                            await Get.to(
                              () => RetailDeliveryDetailScreen(
                                businessId: zid,
                                xcounternum: xcounternum,
                                xcus: displayCustomer,
                                xcusCode: xcus,
                                xdate: xdate,
                                xstatus: xstatus,
                                xstr01: xstr01,
                                businessLabel: zid == AppConfig.zidMollaAgro
                                    ? 'Agro'
                                    : 'Salt',
                                totalAmount: totalAmount,
                                user: widget.user,
                                business: widget.business,
                              ),
                            );
                            _loadDeliveries();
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
                                          xcounternum,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: titleColor,
                                          ),
                                        ),
                                      ),
                                      BusinessTypeBadge(zid: zid),
                                      const SizedBox(width: 6),
                                      if (displayStatus.isNotEmpty)
                                        StatusBadge(status: displayStatus),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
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
      labelWidth: 60,
      spacing: 6,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
