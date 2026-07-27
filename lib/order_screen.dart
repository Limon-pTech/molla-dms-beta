import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import '../utils/snackbar_helper.dart';
import '../utils/modal_sheet_helper.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/common_app_bar.dart';
import 'theme/app_colors.dart';

class OrderScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final String? salesType;
  const OrderScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    this.salesType,
  });

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  // Mode: 'order' or 'visit'
  late String _mode;
  bool get _showVisitToggle => true;

  // Location
  double? _currentLat;
  double? _currentLon;
  bool _isCapturingLocation = false;
  String _locationStatus = 'Location not set';

  static const _primaryLight = Color(0xFFF3E8FF);
  static const _primary = Color(0xFF6D28D9);
  static const _text = Color(0xFF1F2937);
  static const _muted = Color(0xFF6B7280);

  // Visit remarks
  final TextEditingController _visitRemarksController = TextEditingController();

  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _products = [];
  Map<String, dynamic>? _selectedCustomer;
  String? _customerSelectionTime;
  String? _visitStartTime;
  final List<Map<String, dynamic>> _cart = [];
  bool _isLoading = true;
  bool _isPlacingOrder = false;

  // Visit reasons from xcodes
  List<Map<String, dynamic>> _visitReasons = [];
  String? _selectedVisitReason;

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

  List<Map<String, dynamic>> get _salesTypeFilteredCustomers {
    if (widget.salesType == 'Retail') {
      return _customers
          .where((c) => (c['gcus'] ?? '').toString() == 'Retail')
          .toList();
    } else if (widget.salesType == 'Dealer') {
      return _customers
          .where((c) => (c['gcus'] ?? '').toString() == 'Dealer')
          .toList();
    }
    return _customers;
  }

  List<Map<String, dynamic>> get _locationFilteredCustomers {
    final baseCustomers = _salesTypeFilteredCustomers;
    if (_currentLat == null || _currentLon == null) {
      return baseCustomers;
    }

    return baseCustomers.where((c) {
      final cLat = c['lat'];
      final cLon = c['lon'];
      final cRad = c['rad'];

      if (cLat == null || cLon == null || cRad == null) {
        return false;
      }

      final double custLat = double.tryParse(cLat.toString()) ?? 0.0;
      final double custLon = double.tryParse(cLon.toString()) ?? 0.0;
      final double custRad = double.tryParse(cRad.toString()) ?? 0.0;

      final distance = DbHelper.calculateDistance(
        _currentLat!,
        _currentLon!,
        custLat,
        custLon,
      );

      return distance <= custRad;
    }).toList();
  }

  bool get _locationCaptured => _currentLat != null && _currentLon != null;

  Future<void> _pickCustomerWithSearch() async {
    if (!_locationCaptured) {
      SnackBarHelper.showWarning('Please capture location first');
      return;
    }
    final selected =
        await ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
          context: context,
          title: 'Select Customer',
          items: _locationFilteredCustomers,
          hintText: 'Search by ID, Name',
          safeArea: true,
          searchMatcher: (customer, query) {
            final id = (customer['id'] ?? '').toString().toLowerCase();
            final name = (customer['name'] ?? '').toString().toLowerCase();
            final group = (customer['gcus'] ?? '').toString().toLowerCase();
            final phone = (customer['phone'] ?? '').toString().toLowerCase();
            return id.contains(query) ||
                name.contains(query) ||
                group.contains(query) ||
                phone.contains(query);
          },
          itemBuilder: (context, customer) {
            final customerId = (customer['id'] ?? '').toString();
            final customerName = (customer['name'] ?? '').toString();
            return Material(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      customerId.isEmpty ? '-' : customerId,
                      style: const TextStyle(
                        color: Color(0xFF00649A),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      customerName.isEmpty ? 'Unnamed customer' : customerName,
                      style: const TextStyle(
                        color: Color(0xFF5F5F61),
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF545F73),
                ),
                onTap: () => Navigator.pop(context, customer),
              ),
            );
          },
        );

    if (selected != null && mounted) {
      setState(() {
        _selectedCustomer = selected;
        _customerSelectionTime = DateTime.now().toIso8601String();
      });
      await _recalculateAllCommission();
      _submitPratdummyStart();
    }
  }

  void _submitPratdummyStart() {
    final raw = _customerSelectionTime ?? DateTime.now().toIso8601String();
    final datePart = raw.split('T')[0];
    final timePart = raw.contains('T')
        ? raw.split('T')[1].split('.').first
        : raw;
    final dateTimePart = raw.replaceFirst('T', ' ').split('.').first;

    DbHelper.submitPratdummy({
      'businessId': widget.businessId,
      'email': widget.user['email'] ?? '',
      'xdate': datePart,
      'xdesc': timePart,
      'xref': dateTimePart,
      'xintime': dateTimePart,
    });
  }

  void _submitPratdummyEnd() {
    final now = DateTime.now();
    final dateStr = now.toIso8601String().split('T')[0];
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    final dateTimeStr = '$dateStr $timeStr';

    DbHelper.submitPratdummy({
      'businessId': widget.businessId,
      'email': widget.user['email'] ?? '',
      'xdate': dateStr,
      'xdesc': timeStr,
      'xref': dateTimeStr,
      'xintime': dateTimeStr,
    });
  }

  Future<void> _pickVisitReasonWithSearch() async {
    final selected =
        await ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
          context: context,
          title: 'Select Visit Reason',
          items: _visitReasons,
          hintText: 'Search by reason name or code...',
          safeArea: true,
          searchMatcher: (reason, query) {
            final code = (reason['code'] ?? '').toString().toLowerCase();
            final description = (reason['description'] ?? '')
                .toString()
                .toLowerCase();
            return code.contains(query) || description.contains(query);
          },
          itemBuilder: (context, reason) {
            final code = (reason['code'] ?? '').toString();
            final description = (reason['description'] ?? '').toString();
            return Material(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                title: Row(
                  children: [
                    if (code.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF00649A),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          code,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (code.isNotEmpty) const SizedBox(width: 8),
                    Expanded(
                      child: description.isNotEmpty
                          ? Text(
                              description,
                              style: const TextStyle(
                                color: Color(0xFF323235),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            )
                          : const Text(
                              '-',
                              style: TextStyle(
                                color: Color(0xFF323235),
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                    ),
                  ],
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF545F73),
                ),
                onTap: () => Navigator.pop(context, reason),
              ),
            );
          },
        );

    if (selected != null && mounted) {
      setState(() {
        _selectedVisitReason = selected['code']?.toString();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _mode = 'order'; // Default to 'order'
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final customers = await DbHelper.getOrderCustomers(widget.businessId);
    final products = await DbHelper.getProductsMultiBusiness([
      AppConfig.zidMollaSalt,
      AppConfig.zidMollaAgro,
    ]);
    final visitReasons = await DbHelper.getVisitReasons(widget.businessId);
    setState(() {
      _customers = customers;
      _products = products;
      _visitReasons = visitReasons;
      _isLoading = false;
    });
  }

  Future<void> _addToCart(Map<String, dynamic> product, {int qty = 1}) async {
    setState(() {
      final existingIndex = _cart.indexWhere(
        (item) =>
            item['product_id'] == product['id'] &&
            item['businessId'] == product['businessId'],
      );
      if (existingIndex >= 0) {
        _cart[existingIndex]['quantity'] += qty;
      } else {
        _cart.add({
          'product_id': product['id'],
          'name': product['name'],
          'description': product['description'] ?? '',
          'unit': product['unit'] ?? '',
          'xunitalt': product['xunitalt'] ?? '',
          'price': product['price'],
          'quantity': qty,
          'businessId': product['businessId'],
          'businessLabel': product['businessLabel'] ?? '',
          'isFreeItem': false,
          'commissionPerUnit': 0.0,
        });
      }
    });

    await _recalculateFreeItems();
    await _recalculateCommissionForItem(product);
  }

  Future<void> _recalculateCommissionForItem(
    Map<String, dynamic> product,
  ) async {
    final businessId = product['businessId'] as int? ?? widget.businessId;
    final itemCode = product['id']?.toString() ?? '';
    final customerId = _selectedCustomer?['id']?.toString() ?? '';

    final commissionInfo = await DbHelper.getCommissionInfo(
      businessId,
      itemCode,
      salesType: widget.salesType,
      customerId: customerId,
    );

    if (commissionInfo == null) return;

    final commissionPerUnit =
        (commissionInfo['commissionPerUnit'] as num?)?.toDouble() ?? 0.0;

    setState(() {
      final existingIndex = _cart.indexWhere(
        (item) =>
            item['product_id'] == itemCode &&
            item['businessId'] == businessId &&
            item['isFreeItem'] != true,
      );
      if (existingIndex >= 0) {
        _cart[existingIndex]['commissionPerUnit'] = commissionPerUnit;
      }
    });
  }

  Future<void> _recalculateAllCommission() async {
    if (widget.salesType != 'Retail' && widget.salesType != 'Dealer') return;

    final customerId = _selectedCustomer?['id']?.toString() ?? '';

    for (final item in _cart) {
      if (item['isFreeItem'] == true) continue;
      final businessId = item['businessId'] as int? ?? widget.businessId;
      final itemCode = item['product_id']?.toString() ?? '';

      final commissionInfo = await DbHelper.getCommissionInfo(
        businessId,
        itemCode,
        salesType: widget.salesType,
        customerId: customerId,
      );

      if (commissionInfo == null) continue;

      final commissionPerUnit =
          (commissionInfo['commissionPerUnit'] as num?)?.toDouble() ?? 0.0;
      item['commissionPerUnit'] = commissionPerUnit;
    }

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _recalculateFreeItems() async {
    if (widget.salesType != 'Dealer') return;

    // Remove all existing free items
    setState(() {
      _cart.removeWhere((item) => item['isFreeItem'] == true);
    });

    // Group main items by product+business to calculate total qty per main item
    final mainItems = <String, Map<String, dynamic>>{};
    for (final item in _cart) {
      if (item['isFreeItem'] == true) continue;
      final key = '${item['product_id']}|${item['businessId']}';
      if (!mainItems.containsKey(key)) {
        mainItems[key] = {
          'product_id': item['product_id'],
          'businessId': item['businessId'],
          'businessLabel': item['businessLabel'] ?? '',
          'totalQty': 0,
        };
      }
      mainItems[key]!['totalQty'] =
          (mainItems[key]!['totalQty'] as int) +
          (item['quantity'] as int? ?? 0);
    }

    // Check commission for each main item and add free item if applicable
    for (final entry in mainItems.entries) {
      final businessId = entry.value['businessId'] as int? ?? widget.businessId;
      final itemCode = entry.value['product_id']?.toString() ?? '';
      final mainItemQty = entry.value['totalQty'] as int;

      final freeItemData = await DbHelper.checkFreeItem(businessId, itemCode);
      if (freeItemData == null || freeItemData['hasFreeItem'] != true) continue;

      final freeItem = freeItemData['freeItem'] as Map<String, dynamic>?;
      if (freeItem == null) continue;

      final threshold = (freeItem['xvalue01'] as num?)?.toInt() ?? 1;
      final freeQtyPerThreshold = (freeItem['xint01'] as num?)?.toInt() ?? 0;
      final freeItemId = freeItem['xitem']?.toString() ?? '';
      final freeItemDesc = freeItem['xdesc']?.toString() ?? '';

      if (freeItemId.isEmpty || threshold <= 0 || freeQtyPerThreshold <= 0) {
        continue;
      }

      final freeItemQty =
          (mainItemQty / threshold).floor() * freeQtyPerThreshold;
      if (freeItemQty <= 0) continue;

      final unitStk = (freeItem['xunitstk'] ?? '').toString();
      final unitAlt = (freeItem['xunitalt'] ?? '').toString();

      setState(() {
        _cart.add({
          'product_id': freeItemId,
          'name': freeItemId,
          'description': freeItemDesc,
          'unit': unitStk,
          'xunitalt': unitAlt,
          'price': 0,
          'quantity': freeItemQty,
          'businessId': businessId,
          'businessLabel': entry.value['businessLabel']?.toString() ?? '',
          'isFreeItem': true,
        });
      });
    }
  }

  Future<void> _confirmDeleteItem(int index) async {
    final itemName = _cart[index]['name']?.toString() ?? 'Item';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Item'),
          content: Text('Are you sure you want to remove "$itemName"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            SizedBox(
              width: 100, // fixed width
              height: 35, // fixed height
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Delete'),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (confirmed == true) {
      final isFree = _cart[index]['isFreeItem'] == true;
      setState(() {
        _cart.removeAt(index);
      });
      if (!isFree) {
        await _recalculateFreeItems();
      }
      await _recalculateAllCommission();
    }
  }

  double get _totalAmount => _cart.fold(0, (sum, item) {
    // Ensure price is handled as double
    final price = (item['price'] is String)
        ? double.parse(item['price'])
        : (item['price'] as num).toDouble();
    return sum + (price * item['quantity']);
  });

  double get _totalCommission => _cart.fold(0, (sum, item) {
    if (item['isFreeItem'] == true) return sum;
    final commissionPerUnit =
        (item['commissionPerUnit'] as num?)?.toDouble() ?? 0.0;
    final qty = item['quantity'] as int? ?? 0;
    return sum + (commissionPerUnit * qty);
  });

  double get _grandTotal => _totalAmount - _totalCommission;

  Future<void> _showAddItemPopup() async {
    if (!_locationCaptured) {
      SnackBarHelper.showWarning('Please capture location first');
      return;
    }
    await ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
      context: context,
      title: 'Add Item',
      items: _products,
      hintText: 'Search by item name or description...',
      safeArea: true,
      searchMatcher: (product, query) {
        final name = (product['name'] ?? '').toString().toLowerCase();
        final description = (product['description'] ?? '')
            .toString()
            .toLowerCase();
        return name.contains(query) || description.contains(query);
      },
      itemBuilder: (context, product) {
        final unit = (product['unit'] ?? '').toString();
        final altUnit = (product['xunitalt'] ?? '').toString();
        final productBusinessId = product['businessId'] is int
            ? product['businessId'] as int
            : int.tryParse(product['businessId']?.toString() ?? '') ??
                  widget.businessId;
        final rawPrice = product['price'];
        final priceNum = rawPrice is num
            ? rawPrice.toDouble()
            : double.tryParse(rawPrice.toString()) ?? 0.0;
        final xconv = (product['xconv'] is num)
            ? (product['xconv'] as num).toDouble()
            : double.tryParse((product['xconv'] ?? '').toString()) ?? 1.0;
        final effectivePrice = widget.salesType == 'Retail' && xconv > 0
            ? priceNum / xconv
            : priceNum;

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    product['name']?.toString() ?? '',
                    style: const TextStyle(
                      color: Color(0xFF323235),
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (productBusinessId != 0)
                  BusinessTypeBadge(
                    zid: productBusinessId,
                    variant: 'outlined',
                  ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if ((product['description'] ?? '').toString().isNotEmpty)
                  Text(
                    product['description']?.toString() ?? '',
                    style: const TextStyle(
                      color: Color(0xFF5F5F61),
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      _money(effectivePrice),
                      style: const TextStyle(
                        color: Color(0xFF2A78B0),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    if (widget.salesType == 'Retail' && altUnit.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Color(0xFFE8EDF8),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          altUnit,
                          style: const TextStyle(
                            color: Color(0xFF545F73),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ] else if (unit.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Color(0xFFE8EDF8),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          unit,
                          style: const TextStyle(
                            color: Color(0xFF545F73),
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            onTap: () {
              final addProduct = Map<String, dynamic>.from(product);
              addProduct['price'] = effectivePrice;
              _addToCart(addProduct);
              if (mounted) {
                Navigator.pop(context);
              }
            },
          ),
        );
      },
    );
  }

  Future<void> _showUpdateQtyDialog(int index) async {
    final item = _cart[index];
    final controller = TextEditingController(text: '${item['quantity']}');

    final result = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Update Quantity', style: const TextStyle(fontSize: 20)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Quantity',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            SizedBox(
              width: 100, // fixed width
              height: 35, // fixed height
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 10,
                  ),
                ),
                onPressed: () {
                  final newQty = int.tryParse(controller.text);
                  Navigator.pop(context, newQty);
                },
                child: const Text('Update'),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    if (result != null && result > 0) {
      setState(() {
        _cart[index]['quantity'] = result;
      });
      final isFree = _cart[index]['isFreeItem'] == true;
      if (!isFree) {
        await _recalculateFreeItems();
      }
      await _recalculateCommissionForItem(_cart[index]);
    } else if (result != null && result <= 0) {
      final isFree = _cart[index]['isFreeItem'] == true;
      setState(() {
        _cart.removeAt(index);
      });
      if (!isFree) {
        await _recalculateFreeItems();
      }
      await _recalculateAllCommission();
    }
  }

  Future<void> _placeOrder() async {
    if (_isPlacingOrder) return;

    if (!_locationCaptured) {
      SnackBarHelper.showWarning('Please capture location first');
      return;
    }
    if (_selectedCustomer == null) {
      SnackBarHelper.showWarning('Please select a customer');
      return;
    }
    if (_cart.isEmpty) {
      SnackBarHelper.showWarning('Cart is empty');
      return;
    }

    setState(() => _isPlacingOrder = true);

    try {
      await _recalculateAllCommission();

      // Group cart items by businessId (Salt: ${AppConfig.zidMollaSalt}, Agro: ${AppConfig.zidMollaAgro})
      final Map<int, List<Map<String, dynamic>>> itemsByBusiness = {};
      for (final item in _cart) {
        if (item['isFreeItem'] == true) continue;
        final businessId = item['businessId'] as int? ?? widget.businessId;
        itemsByBusiness.putIfAbsent(businessId, () => []);
        itemsByBusiness[businessId]!.add(item);
      }

      final List<String> createdOrders = [];

      // Create separate order for each business
      for (final entry in itemsByBusiness.entries) {
        final businessId = entry.key;
        final items = entry.value;

        // Calculate total for this business
        final total = items.fold<double>(0.0, (sum, item) {
          final price = item['price'] is String
              ? double.tryParse(item['price']) ?? 0.0
              : (item['price'] as num?)?.toDouble() ?? 0.0;
          final qty = item['quantity'] as int? ?? 1;
          return sum + (price * qty);
        });

        final orderId = await DbHelper.createOrder(
          businessId,
          _selectedCustomer!['id']?.toString() ?? '',
          total,
          items,
          email: widget.user['email']?.toString(),
          xtype: widget.salesType,
          xmastime: _customerSelectionTime,
        );

        if (orderId != null && orderId.isNotEmpty) {
          createdOrders.add(orderId);
        }
      }

      if (createdOrders.isNotEmpty) {
        if (!mounted) return;
        final message = createdOrders.length == 1
            ? 'Order ${createdOrders.first} placed successfully!'
            : 'Orders ${createdOrders.join(', ')} placed successfully!';
        SnackBarHelper.showSuccess(message);
        _submitPratdummyEnd();
        Navigator.pop(context);
      } else {
        if (!mounted) return;
        SnackBarHelper.showError('Failed to place order');
      }
    } finally {
      if (mounted) {
        setState(() => _isPlacingOrder = false);
      }
    }
  }

  Future<void> _captureLocation() async {
    setState(() => _isCapturingLocation = true);
    try {
      final position = await DbHelper.getCurrentPosition();
      if (position != null && mounted) {
        setState(() {
          _currentLat = position.latitude;
          _currentLon = position.longitude;
          _locationStatus =
              'Location: ${_currentLat!.toStringAsFixed(6)}, ${_currentLon!.toStringAsFixed(6)}';
          _isCapturingLocation = false;
        });
        // Reload customers with location filter
        await _loadData();
      } else {
        if (mounted) {
          setState(() {
            _locationStatus = 'Failed to get location';
            _isCapturingLocation = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _locationStatus = 'Error: $e';
          _isCapturingLocation = false;
        });
      }
    }
  }

  Future<void> _saveVisit() async {
    if (!_locationCaptured) {
      SnackBarHelper.showWarning('Please capture location first');
      return;
    }
    if (_selectedCustomer == null) {
      SnackBarHelper.showWarning('Please select a customer');
      return;
    }

    final success = await DbHelper.saveVisit(
      widget.businessId,
      _selectedCustomer!['id']?.toString() ?? '',
      _currentLat!,
      _currentLon!,
      _selectedVisitReason ?? '',
      _visitRemarksController.text,
      email: widget.user['email']?.toString(),
      startTime: _visitStartTime,
      xtype: _selectedCustomer!['gcus']?.toString(),
    );

    if (success && mounted) {
      SnackBarHelper.showSuccess('Visit saved successfully!');
      Navigator.pop(context);
    } else {
      if (mounted) {
        SnackBarHelper.showError('Failed to save visit');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const surfaceLowColor = Color(0xFFF6F3F4);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);
    const orderColor = Color.fromARGB(255, 0, 100, 154);
    const visitColor = Color.fromARGB(255, 0, 170, 113);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: _mode == 'order' ? 'Take New Order' : 'Customer Visit',
        elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh_rounded, color: surfaceColor),
            tooltip: 'Refresh',
          ),
        ],
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: titleColor,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(25, 12, 25, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),
                          // Mode Toggle (only show if Visit is allowed)
                          if (_showVisitToggle)
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'Order',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    selected: _mode == 'order',
                                    onSelected: (selected) {
                                      if (selected) {
                                        setState(() => _mode = 'order');
                                      }
                                    },
                                    selectedColor: orderColor.withValues(
                                      alpha: 0.15,
                                    ),
                                    labelStyle: TextStyle(
                                      color: _mode == 'order'
                                          ? orderColor
                                          : subtitleColor,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      side: const BorderSide(
                                        color: Color.fromARGB(
                                          255,
                                          230,
                                          230,
                                          230,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ChoiceChip(
                                    label: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3,
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'Visit',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    selected: _mode == 'visit',
                                    onSelected: (selected) {
                                      if (selected) {
                                        setState(() {
                                          _mode = 'visit';
                                          _visitStartTime = DateTime.now()
                                              .toIso8601String();
                                        });
                                      }
                                    },
                                    selectedColor: visitColor.withValues(
                                      alpha: 0.15,
                                    ),
                                    labelStyle: TextStyle(
                                      color: _mode == 'visit'
                                          ? visitColor
                                          : subtitleColor,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      side: const BorderSide(
                                        color: Color.fromARGB(
                                          255,
                                          230,
                                          230,
                                          230,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 16),
                          // Location Capture Section
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: surfaceLowColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on,
                                      color: primaryColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Current Location',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: titleColor,
                                        ),
                                      ),
                                    ),
                                    FittedBox(
                                      child: ElevatedButton.icon(
                                        onPressed: _isCapturingLocation
                                            ? null
                                            : _captureLocation,
                                        icon: _isCapturingLocation
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Colors.white,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.my_location,
                                                size: 14,
                                              ),
                                        label: Text(
                                          _currentLat == null
                                              ? 'Capture'
                                              : 'Update',
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: primaryColor,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 10,
                                          ),
                                          minimumSize: const Size(0, 0),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _locationStatus,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: _currentLat != null
                                        ? const Color(0xFF2A78B0)
                                        : subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 30),
                          const Text(
                            '1. CUSTOMER DETAILS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Material(
                            color: _selectedCustomer == null
                                ? surfaceLowColor
                                : surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: _pickCustomerWithSearch,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                child: _selectedCustomer == null
                                    ? Row(
                                        children: [
                                          const Icon(
                                            Icons.search,
                                            color: subtitleColor,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Search customer name or ID...',
                                              style: TextStyle(
                                                color: subtitleColor,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const Text(
                                            'SELECT',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF4A7AA4),
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                      )
                                    : Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFF00649A,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  'ID: ${_selectedCustomer!['id']?.toString() ?? '-'}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                              const Spacer(),
                                              const Text(
                                                'CHANGE',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF4A7AA4),
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            _selectedCustomer!['name']
                                                    ?.toString() ??
                                                'Unnamed customer',
                                            style: const TextStyle(
                                              color: titleColor,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              if ((_selectedCustomer!['gcus'] ??
                                                      '')
                                                  .toString()
                                                  .isNotEmpty) ...[
                                                const Icon(
                                                  Icons.group,
                                                  size: 14,
                                                  color: subtitleColor,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _selectedCustomer!['gcus']
                                                          ?.toString() ??
                                                      '',
                                                  style: const TextStyle(
                                                    color: subtitleColor,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                const SizedBox(width: 16),
                                              ],
                                              if ((_selectedCustomer!['phone'] ??
                                                      '')
                                                  .toString()
                                                  .isNotEmpty) ...[
                                                const Icon(
                                                  Icons.phone,
                                                  size: 14,
                                                  color: subtitleColor,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _selectedCustomer!['phone']
                                                          ?.toString() ??
                                                      '',
                                                  style: const TextStyle(
                                                    color: subtitleColor,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                          // Visit Mode: Show Remarks Input
                          if (_mode == 'visit') ...[
                            const SizedBox(height: 30),
                            const Text(
                              '2. VISIT REASON',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            // Visit Reason Dropdown
                            Material(
                              color: _selectedVisitReason == null
                                  ? surfaceLowColor
                                  : surfaceColor,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                onTap: _pickVisitReasonWithSearch,
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 16,
                                  ),
                                  child: _selectedVisitReason == null
                                      ? Row(
                                          children: [
                                            const Icon(
                                              Icons.search,
                                              color: subtitleColor,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                'Select Visit Reason...',
                                                style: TextStyle(
                                                  color: subtitleColor,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            const Text(
                                              'SELECT',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF4A7AA4),
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                          ],
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF00649A,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    _selectedVisitReason
                                                            ?.toString() ??
                                                        '-',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                                ),
                                                const Spacer(),
                                                const Text(
                                                  'CHANGE',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: Color(0xFF4A7AA4),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              _visitReasons
                                                      .firstWhere(
                                                        (r) =>
                                                            r['code']
                                                                ?.toString() ==
                                                            _selectedVisitReason,
                                                        orElse: () => {},
                                                      )['description']
                                                      ?.toString() ??
                                                  _selectedVisitReason
                                                      ?.toString() ??
                                                  '-',
                                              style: const TextStyle(
                                                color: titleColor,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 30),
                            const Text(
                              '3. VISIT REMARKS',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(0),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: surfaceLowColor),
                              ),
                              child: TextField(
                                controller: _visitRemarksController,
                                maxLines: 4,
                                style: const TextStyle(fontSize: 14),
                                decoration: const InputDecoration(
                                  hintText: 'Enter visit remarks...',
                                  hintStyle: TextStyle(fontSize: 14),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.all(10),
                                ),
                              ),
                            ),
                            const SizedBox(height: 30),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _selectedCustomer == null
                                    ? null
                                    : _saveVisit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Save Visit',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          // Order Mode: Show Items and Cart
                          if (_mode == 'order') ...[
                            const SizedBox(height: 30),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                const Text(
                                  '2. ADD INVENTORY',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                    color: subtitleColor,
                                  ),
                                ),

                                const SizedBox(width: 25),

                                SizedBox(
                                  width: 80,
                                  height: 24,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 2,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      elevation: 0,
                                      backgroundColor: const Color.fromARGB(
                                        255,
                                        222,
                                        53,
                                        19,
                                      ),
                                    ),
                                    onPressed: () => _showAddItemPopup(),
                                    child: const Text(
                                      'Add Item',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_cart.isEmpty)
                              Column(
                                children: [
                                  const SizedBox(height: 5),
                                  _buildEmptySummary(),
                                ],
                              )
                            else ...[
                              ...List.generate(_cart.length, (index) {
                                final item = _cart[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        height: 56,
                                        width: 56,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE8EDF8),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.inventory_2_outlined,
                                          color: primaryColor,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  item['name']?.toString() ??
                                                      '',
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    color: titleColor,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                SizedBox(width: 10),
                                                if ((item['businessLabel'] ??
                                                        '')
                                                    .toString()
                                                    .isNotEmpty)
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 4,
                                                          vertical: 1,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          item['businessLabel'] ==
                                                              'Salt'
                                                          ? const Color(
                                                              0xFFFFF3E0,
                                                            )
                                                          : const Color(
                                                              0xFFE8F5E9,
                                                            ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            3,
                                                          ),
                                                      border: Border.all(
                                                        color:
                                                            item['businessLabel'] ==
                                                                'Salt'
                                                            ? const Color(
                                                                0xFFFF9800,
                                                              )
                                                            : const Color(
                                                                0xFF4CAF50,
                                                              ),
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      item['businessLabel']
                                                              ?.toString() ??
                                                          '',
                                                      style: TextStyle(
                                                        color:
                                                            item['businessLabel'] ==
                                                                'Salt'
                                                            ? const Color(
                                                                0xFFE65100,
                                                              )
                                                            : const Color(
                                                                0xFF2E7D32,
                                                              ),
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 9,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            if ((item['description'] ?? '')
                                                .toString()
                                                .isNotEmpty)
                                              Text(
                                                item['description']
                                                        ?.toString() ??
                                                    '',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Color(0xFF5F5F61),
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                Text(
                                                  _money(item['price']),
                                                  style: const TextStyle(
                                                    color: Color(0xFF2A78B0),
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                if (widget.salesType == 'Retail'
                                                    ? (item['xunitalt'] ?? '')
                                                          .toString()
                                                          .isNotEmpty
                                                    : (item['unit'] ?? '')
                                                          .toString()
                                                          .isNotEmpty) ...[
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 4,
                                                          vertical: 1,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFE8EDF8,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            3,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      widget.salesType ==
                                                              'Retail'
                                                          ? (item['xunitalt'] ??
                                                                    '')
                                                                .toString()
                                                          : (item['unit'] ?? '')
                                                                .toString(),
                                                      style: const TextStyle(
                                                        color: Color(
                                                          0xFF545F73,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 10,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                                if (item['isFreeItem'] ==
                                                    true) ...[
                                                  const SizedBox(width: 8),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFF4CAF50,
                                                      ).withValues(alpha: 0.12),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            4,
                                                          ),
                                                      border: Border.all(
                                                        color:
                                                            const Color(
                                                              0xFF4CAF50,
                                                            ).withValues(
                                                              alpha: 0.7,
                                                            ),
                                                        width: 0.5,
                                                      ),
                                                    ),
                                                    child: const Text(
                                                      'FREE',
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        color: Color(
                                                          0xFF2E7D32,
                                                        ),
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: 0.5,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () =>
                                            _showUpdateQtyDialog(index),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF0EDEF),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          child: Text(
                                            '${item['quantity']}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                              color: Color(0xFF323235),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete,
                                          color: Colors.red,
                                          size: 23,
                                        ),
                                        onPressed: () =>
                                            _confirmDeleteItem(index),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                            const SizedBox(height: 30),
                            const Text(
                              '3. ORDER SUMMARY',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: subtitleColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: surfaceLowColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _summaryRow(
                                    'Subtotal (${_cart.fold<int>(0, (s, i) => s + (i['quantity'] as int))} items)',
                                    _money(_totalAmount),
                                  ),
                                  if (_totalCommission > 0) ...[
                                    const SizedBox(height: 6),
                                    _summaryRow(
                                      'Commission',
                                      '-${_money(_totalCommission)}',
                                      valueColor: const Color(0xFF2E7D32),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  const Divider(
                                    height: 1,
                                    color: Color.fromARGB(255, 182, 182, 182),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'GRAND TOTAL',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: subtitleColor,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                      Text(
                                        _money(_grandTotal),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          color: Color(0xFF2A78B0),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 30),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _isPlacingOrder ? null : _placeOrder,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: _isPlacingOrder
                                    ? const SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Place Order',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 16,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySummary() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.shopping_bag_outlined, color: _primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'No items added',
                  style: TextStyle(
                    color: _text,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Tap Add Item to select products for this order.',
                  style: TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF5F5F61),
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? const Color(0xFF323235),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
