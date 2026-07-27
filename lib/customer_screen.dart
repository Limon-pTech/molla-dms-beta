import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'add_customer_screen.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/status_badge.dart';

import '../utils/snackbar_helper.dart';
import '../theme/app_colors.dart';

class CustomerScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  const CustomerScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> {
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _filteredCustomers = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  String? _selectedStatusFilter;
  final List<String> _statusOptions = [
    'All',
    'Draft',
    'Requested',
    'Approved',
    'Rejected',
  ];
  static final Map<String, String> _osmHeaders = {
    'User-Agent': 'DMS/1.0 (com.example.dms; support@dms.local)',
    'Referer': 'https://www.openstreetmap.org/',
  };

  double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  void _showCustomerMap(Map<String, dynamic> customer) {
    final lat = _toDouble(customer['lat']);
    final lon = _toDouble(customer['lon']);

    if (lat == null || lon == null) {
      SnackBarHelper.showError('No valid customer location found.');
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            customer['name']?.toString().trim().isNotEmpty == true
                ? customer['name'].toString()
                : 'Customer Location',
          ),
          content: SizedBox(
            width: 340,
            height: 280,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(lat, lon),
                  initialZoom: 15,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png?v=2',
                    userAgentPackageName: 'com.example.dms',
                    tileProvider: NetworkTileProvider(
                      headers: Map<String, String>.from(_osmHeaders),
                    ),
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(lat, lon),
                        width: 60,
                        height: 60,
                        child: const Icon(
                          Icons.location_pin,
                          color: Colors.red,
                          size: 40,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    setState(() => _isLoading = true);
    final customers = await DbHelper.getCustomers(widget.businessId);
    setState(() {
      _customers = customers;
      _applyFilters();
      _isLoading = false;
    });
  }

  void _applyFilters() {
    var filtered = List<Map<String, dynamic>>.from(_customers);

    // Apply search filter
    final searchQuery = _searchController.text.toLowerCase().trim();
    if (searchQuery.isNotEmpty) {
      filtered = filtered.where((customer) {
        final name = (customer['name'] ?? '').toString().toLowerCase();
        final phone = (customer['phone'] ?? '').toString().toLowerCase();
        final address = (customer['address'] ?? '').toString().toLowerCase();
        return name.contains(searchQuery) ||
            phone.contains(searchQuery) ||
            address.contains(searchQuery);
      }).toList();
    }

    // Apply status filter
    if (_selectedStatusFilter != null && _selectedStatusFilter != 'All') {
      filtered = filtered.where((customer) {
        final status = (customer['status'] ?? '').toString();
        return status == _selectedStatusFilter;
      }).toList();
    }

    setState(() {
      _filteredCustomers = filtered;
    });
  }

  Future<void> _navigateToAddCustomer({
    Map<String, dynamic>? existingCustomer,
  }) async {
    final result = await Get.to(
      () => AddCustomerScreen(
        businessId: widget.businessId,
        user: widget.user,
        business: widget.business,
        existingCustomer: existingCustomer,
      ),
    );

    if (result == true) {
      _loadCustomers();
    }
  }

  Future<void> _requestApproval(Map<String, dynamic> customer) async {
    final xrow = customer['id'];
    if (xrow == null) return;
    final success = await DbHelper.updateCustomer(
      widget.businessId,
      xrow as int,
      status: 'Requested',
    );
    if (success && mounted) {
      SnackBarHelper.showSuccess('Customer submitted for approval!');
      _loadCustomers();
    } else if (mounted) {
      SnackBarHelper.showError('Failed to submit for approval.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: CommonAppBar(
        title: 'Customers',
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: false,
        leadingIconColor: const Color(0xFF1E293B),
        leadingIconSize: 20,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E293B),
        ),
        extraActions: [
          IconButton(
            onPressed: _loadCustomers,
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => _applyFilters(),
              decoration: InputDecoration(
                hintText: 'Search customers...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _applyFilters();
                        },
                      )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedStatusFilter ?? 'All',
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      prefixIcon: Icon(Icons.filter_list_rounded, size: 20),
                    ),
                    items: _statusOptions.map((status) {
                      return DropdownMenuItem(
                        value: status,
                        child: Text(
                          status,
                          style: const TextStyle(fontSize: 14),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedStatusFilter = value;
                        _applyFilters();
                      });
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Text(
                    '${_filteredCustomers.length} Found',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6366F1),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredCustomers.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 64,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No customers found',
                          style: TextStyle(
                            fontSize: 16,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                    itemCount: _filteredCustomers.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final customer = _filteredCustomers[index];
                      final status = (customer['status'] ?? '').toString();
                      return Card(
                        child: InkWell(
                          onTap: () => _navigateToAddCustomer(
                            existingCustomer: customer,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  height: 48,
                                  width: 48,
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF6366F1,
                                    ).withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      (customer['name'] ?? '?')[0]
                                          .toUpperCase(),
                                      style: const TextStyle(
                                        color: Color(0xFF6366F1),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 20,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        customer['name'] ?? 'Unnamed',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF1E293B),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        customer['phone'] ?? 'No phone',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    StatusBadge(status: status),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: const Icon(
                                            Icons.map_rounded,
                                            size: 20,
                                            color: Color(0xFF6366F1),
                                          ),
                                          onPressed: () =>
                                              _showCustomerMap(customer),
                                        ),
                                        if (status.toLowerCase() ==
                                            'draft') ...[
                                          const SizedBox(width: 12),
                                          IconButton(
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            icon: const Icon(
                                              Icons.send_rounded,
                                              size: 20,
                                              color: Color(0xFF10B981),
                                            ),
                                            onPressed: () =>
                                                _requestApproval(customer),
                                          ),
                                        ],
                                      ],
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
      floatingActionButton: FloatingActionButton(
        onPressed: () => _navigateToAddCustomer(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
