import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';

class DeliveryScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  const DeliveryScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _deliveries = [];
  bool _isLoading = true;

  String get _currency {
    final currency = widget.business['currency']?.toString().trim();
    final symbol = AppConfig.getCurrencySymbol(currency);
    if (symbol.isEmpty) return '\$';
    return symbol;
  }

  String _money(dynamic amount) {
    final number = amount is num
        ? amount.toDouble()
        : double.tryParse(amount.toString()) ?? 0.0;
    return '$_currency ${number.toStringAsFixed(2)}';
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final allOrders = await DbHelper.getOrders(widget.businessId);
    // Only show pending orders for delivery assignment
    _orders = allOrders.where((o) => o['status'] == 'pending').toList();
    _deliveries = await DbHelper.getDeliveries(widget.businessId);
    setState(() => _isLoading = false);
  }

  Future<void> _assignDelivery(int orderId) async {
    final success = await DbHelper.createDelivery(orderId);
    if (success) {
      _loadData();
    }
  }

  Future<void> _updateStatus(int deliveryId, int orderId, String status) async {
    final success = await DbHelper.updateDeliveryStatus(
      deliveryId,
      orderId,
      status,
    );
    if (success) {
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: CommonAppBar(
          title: 'Manage Deliveries',
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
          showBackButton: false,
          showHomeButton: true,
          onHomePressed: _goDashboard,
          bottom: const TabBar(
            tabs: [
              Tab(
                text: 'Pending Assignment',
                icon: Icon(Icons.assignment_late),
              ),
              Tab(text: 'Active Deliveries', icon: Icon(Icons.delivery_dining)),
            ],
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
          ),
        ),
        body: TabBarView(
          children: [_buildPendingOrdersTab(), _buildActiveDeliveriesTab()],
        ),
      ),
    );
  }

  Widget _buildPendingOrdersTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_orders.isEmpty) {
      return const Center(
        child: Text('No orders pending delivery assignment.'),
      );
    }

    return ListView.builder(
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        final order = _orders[index];
        return Card(
          margin: const EdgeInsets.all(8),
          child: ListTile(
            title: Text('Order #${order['id']} - ${order['customer_name']}'),
            subtitle: Text('Total: ${_money(order['xtotamttemp'] is num ? (order['xtotamttemp'] as num).toDouble() : double.tryParse((order['xtotamttemp'] ?? '0').toString()) ?? 0.0)}'),
            trailing: ElevatedButton(
              onPressed: () => _assignDelivery(order['id']),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              child: const Text('Assign Delivery'),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActiveDeliveriesTab() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_deliveries.isEmpty) {
      return const Center(child: Text('No active deliveries.'));
    }

    return ListView.builder(
      itemCount: _deliveries.length,
      itemBuilder: (context, index) {
        final delivery = _deliveries[index];
        return Card(
          margin: const EdgeInsets.all(8),
          child: ListTile(
            title: Text(
              'Order #${delivery['order_id']} - ${delivery['customer_name']}',
            ),
            subtitle: Text(
              'Address: ${delivery['address']}\nStatus: ${delivery['status']}',
            ),
            trailing: delivery['status'] != 'delivered'
                ? DropdownButton<String>(
                    value: delivery['status'],
                    items: ['assigned', 'in-progress', 'delivered']
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s.toUpperCase(),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        _updateStatus(
                          delivery['id'],
                          delivery['order_id'],
                          val,
                        );
                      }
                    },
                  )
                : const Icon(Icons.check_circle, color: Colors.green),
            isThreeLine: true,
          ),
        );
      },
    );
  }
}
