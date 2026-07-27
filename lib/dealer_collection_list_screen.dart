import 'package:dms/utils/common_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dealer_collection_screen.dart';
import 'dealer_collection_detail_screen.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/status_badge.dart';
import '../widgets/business_type_badge.dart';
import 'theme/app_colors.dart';
import 'widgets/info_row.dart';

class DealerCollectionListScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const DealerCollectionListScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<DealerCollectionListScreen> createState() =>
      _DealerCollectionListScreenState();
}

class _DealerCollectionListScreenState
    extends State<DealerCollectionListScreen> {
  List<Map<String, dynamic>> _collections = [];
  List<Map<String, dynamic>> _filteredCollections = [];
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
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    setState(() => _isLoading = true);
    final collections = await DbHelper.getDealerCollections();
    setState(() {
      _collections = collections;
      _filteredCollections = collections;
      _isLoading = false;
    });
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredCollections = _collections.where((c) {
        final rec = (c['xrecnum'] ?? '').toString().toLowerCase();
        final cus = (c['xcus'] ?? '').toString().toLowerCase();
        final name = (c['customer_name'] ?? '').toString().toLowerCase();
        return rec.contains(query) ||
            cus.contains(query) ||
            name.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _filteredCollections = _collections);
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
        title: 'Dealer Collections',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadCollections,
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
                  hintText: 'Search by receipt, customer name...',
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
            // Count
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_filteredCollections.length}/${_collections.length} Receipts',
                    style: const TextStyle(
                      color: subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredCollections.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.payments_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _collections.isEmpty
                                ? 'No collections found'
                                : 'No matching collections',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_collections.isEmpty) ...[
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => _navigateToForm(),
                              icon: const Icon(Icons.add),
                              label: const Text('Add New Collection'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount: _filteredCollections.length,
                      itemBuilder: (context, index) {
                        final col = _filteredCollections[index];
                        final xrecnum = col['xrecnum']?.toString() ?? 'Unknown';
                        final xdate = col['xdate']?.toString() ?? '-';
                        final xtype = col['xtype']?.toString() ?? '';
                        final xcus = col['xcus']?.toString() ?? '-';
                        final customerName =
                            col['customer_name']?.toString() ?? '';
                        final displayCustomer = customerName.isNotEmpty
                            ? customerName
                            : xcus;
                        final xprime = _money(col['xprime']);
                        final xstatus = (col['xstatus'] ?? '').toString();
                        final zid = col['zid'] is int
                            ? col['zid'] as int
                            : int.tryParse(col['zid']?.toString() ?? '') ?? 0;

                        return GestureDetector(
                          onTap: () {
                            final displayCustomer = customerName.isNotEmpty
                                ? customerName
                                : xcus;
                            Get.to(
                              () => DealerCollectionDetailScreen(
                                zid: zid,
                                xrecnum: xrecnum,
                                xcus: xcus,
                                xdate: xdate,
                                xstatus: xstatus,
                                xtype: xtype,
                                xprime: xprime,
                                customerName: displayCustomer,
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
                                          xrecnum,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15,
                                            color: titleColor,
                                          ),
                                        ),
                                      ),
                                      BusinessTypeBadge(zid: zid),
                                      const SizedBox(width: 6),
                                      if (xstatus.isNotEmpty)
                                        StatusBadge(status: xstatus),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _buildInfoRow('Customer', displayCustomer),
                                  const SizedBox(height: 2),
                                  _buildInfoRow(
                                    'Date',
                                    CommonUtils.formatDate(xdate),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildInfoRow(
                                          'Total',
                                          '${AppConfig.getCurrencySymbol(widget.business['currency'])} $xprime',
                                          valueColor: AppColors.primaryDark,
                                        ),
                                      ),
                                      StatusBadge(
                                        status: xtype.isEmpty
                                            ? 'Unknown'
                                            : xtype,
                                        customColors: {
                                          'cash': Color.fromARGB(
                                            255,
                                            0,
                                            170,
                                            113,
                                          ),
                                          'unknown': const Color(0xFF6366F1),
                                          if (xtype.toLowerCase() != 'cash' &&
                                              xtype.toLowerCase() != 'unknown')
                                            xtype.toLowerCase(): const Color(
                                              0xFF6366F1,
                                            ),
                                        },
                                      ),
                                    ],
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
      floatingActionButton: FloatingActionButton(
        onPressed: () => _navigateToForm(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Future<void> _navigateToForm() async {
    await Get.to(
      () =>
          DealerCollectionScreen(user: widget.user, business: widget.business),
    );
    _loadCollections();
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return InfoRow(
      padding: const EdgeInsets.symmetric(vertical: 2),
      label: label,
      value: value,
      labelWidth: 70,
      spacing: 6,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
