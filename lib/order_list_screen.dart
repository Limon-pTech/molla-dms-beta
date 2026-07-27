import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import 'order_screen.dart';
import 'order_preview_screen.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';
import 'theme/app_colors.dart';
import 'utils/common_utils.dart';
import 'widgets/info_row.dart';
import 'widgets/status_badge.dart';

class OrderListScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final String? salesType;
  const OrderListScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    this.salesType,
  });

  @override
  State<OrderListScreen> createState() => _OrderListScreenState();
}

class _OrderListScreenState extends State<OrderListScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _filteredOrders = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMoreOrders = true;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  static const int _pageSize = 15;
  int _currentOffset = 0;

  String _money(dynamic amount) {
    final currency = widget.business['currency']?.toString().trim();
    final symbol = AppConfig.getCurrencySymbol(currency);
    final number = amount is num
        ? amount.toDouble()
        : double.tryParse(amount.toString()) ?? 0.0;
    return '$symbol ${number.toStringAsFixed(2)}';
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadOrders();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || !_hasMoreOrders) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll >= maxScroll - 200) {
      _loadMoreOrders();
    }
  }

  Future<void> _loadOrders({bool reset = true}) async {
    if (!mounted) return;
    if (reset) {
      setState(() => _isLoading = true);
      _currentOffset = 0;
      _hasMoreOrders = true;
    }
    final xtype = widget.salesType;
    final limit = _pageSize;
    final offset = _currentOffset;

    // Fetch orders from both businesses IN PARALLEL
    final results = await Future.wait([
      DbHelper.getOrders(
        AppConfig.zidMollaSalt,
        xtype: xtype,
        limit: limit,
        offset: offset,
        email: widget.user['email']?.toString(),
      ),
      DbHelper.getOrders(
        AppConfig.zidMollaAgro,
        xtype: xtype,
        limit: limit,
        offset: offset,
        email: widget.user['email']?.toString(),
      ),
    ]);
    final saltOrders = results[0];
    final agroOrders = results[1];
    final allOrders = [...saltOrders, ...agroOrders];

    // Commission is now returned directly from the server query,
    // no need for N+1 per-order item fetches

    // Sort by created_at descending
    allOrders.sort((a, b) {
      final aTime = a['created_at']?.toString() ?? '';
      final bTime = b['created_at']?.toString() ?? '';
      return bTime.compareTo(aTime);
    });

    if (!mounted) return;
    setState(() {
      if (reset) {
        _orders = allOrders;
        _filteredOrders = allOrders;
      } else {
        _orders.addAll(allOrders);
        _filteredOrders.addAll(allOrders);
      }
      _hasMoreOrders = allOrders.length >= _pageSize;
      _currentOffset += allOrders.length;
      _isLoading = false;
      _isLoadingMore = false;
    });
  }

  Future<void> _loadMoreOrders() async {
    if (_isLoadingMore || !_hasMoreOrders) return;
    setState(() => _isLoadingMore = true);
    await _loadOrders(reset: false);
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredOrders = _orders.where((o) {
        final id = (o['id'] ?? '').toString().toLowerCase();
        final customerId = (o['customer_id'] ?? '').toString().toLowerCase();
        return id.contains(query) || customerId.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _filteredOrders = _orders;
    });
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
        title: widget.salesType != null
            ? '${widget.salesType} Orders'
            : 'Order List',
        elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadOrders,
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
                  hintText: 'Search by order ID or customer...',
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
            // Order Count
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_filteredOrders.length}/${_orders.length} Orders',
                    style: const TextStyle(
                      color: subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            // Order List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredOrders.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.shopping_bag_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _orders.isEmpty
                                ? 'No orders found'
                                : 'No matching orders',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_orders.isEmpty) ...[
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: () async {
                                await Get.to(
                                  () => OrderScreen(
                                    businessId: widget.businessId,
                                    user: widget.user,
                                    business: widget.business,
                                    salesType: widget.salesType,
                                  ),
                                );
                                // Refresh orders when returning from OrderScreen
                                _loadOrders();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Create New Order'),
                            ),
                          ],
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount:
                          _filteredOrders.length + (_isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _filteredOrders.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: primaryColor,
                              ),
                            ),
                          );
                        }
                        final order = _filteredOrders[index];
                        final status = (order['status'] ?? 'Requested')
                            .toString();
                        return Card(
                          margin: const EdgeInsets.only(bottom: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    order['id']?.toString() ?? 'Unknown',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: titleColor,
                                    ),
                                  ),
                                ),
                                StatusBadge(status: status),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                _buildInfoRow(
                                  'ID',
                                  order['customer_id']?.toString() ?? '-',
                                ),
                                if (order['customer_name']
                                        ?.toString()
                                        .isNotEmpty ==
                                    true) ...[
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Name',
                                    order['customer_name']?.toString() ?? '-',
                                  ),
                                ],
                                if (order['order_date'] != null) ...[
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Date',
                                    CommonUtils.formatDate(
                                      order['order_date'].toString(),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 0),
                                _buildInfoRow(
                                  'Total',
                                  _money(
                                    order['xtotamttemp'] is num
                                        ? (order['xtotamttemp'] as num)
                                              .toDouble()
                                        : double.tryParse(
                                                (order['xtotamttemp'] ?? '0')
                                                    .toString(),
                                              ) ??
                                              0.0,
                                  ),
                                  valueColor: AppColors.primaryDark,
                                ),
                              ],
                            ),
                            onTap: () {
                              final orderZid = order['zid'] is int
                                  ? order['zid'] as int
                                  : int.tryParse(
                                          (order['zid'] ?? '').toString(),
                                        ) ??
                                        widget.businessId;
                              Get.to(
                                () => OrderPreviewScreen(
                                  businessId: orderZid,
                                  order: order,
                                  user: widget.user,
                                  business: widget.business,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Get.to(
            () => OrderScreen(
              businessId: widget.businessId,
              user: widget.user,
              business: widget.business,
              salesType: widget.salesType,
            ),
          );
          // Refresh orders when returning from OrderScreen
          _loadOrders();
        },
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return InfoRow(
      padding: const EdgeInsets.symmetric(vertical: 4),
      label: label,
      value: value,
      labelWidth: 45,
      spacing: 3,
      valueFontWeight: FontWeight.w500,
      valueColor: valueColor,
    );
  }
}
