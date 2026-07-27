import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

import '../config/app_config.dart' show AppConfig;
import 'api_config.dart';

/// HTTP client for the DMS REST API. Database credentials stay on the server only.
class DbHelper {
  DbHelper._();

  static Map<String, String> get _headers => {
    'Content-Type': 'application/json; charset=utf-8',
    if (ApiConfig.apiKey.isNotEmpty) 'X-API-Key': ApiConfig.apiKey,
  };

  static Uri _uri(String path, [Map<String, String>? query]) {
    final base = ApiConfig.resolvedBaseUrl;
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  /// Fetch role-based menus from appmenu table (cached at login time)
  static Future<List<Map<String, dynamic>>> getMenus(
    int businessId,
    int minRole,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/menus', {
          'businessId': '$businessId',
          'minRole': '$minRole',
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Menus Error: $e');
      return [];
    }
  }

  /// Optional: verify API is reachable. Safe to skip if the server is down at startup.
  static Future<void> initDb() async {
    try {
      final r = await http
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) {
        debugPrint('API health check: HTTP ${r.statusCode}');
      }
    } catch (e) {
      debugPrint(
        'API health check failed (app may still work when online): $e',
      );
    }
  }

  static Future<bool> signup(
    String name,
    String email,
    String password,
    int businessId,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/signup'),
        headers: _headers,
        body: jsonEncode({
          'name': name,
          'email': email,
          'password': password,
          'businessId': businessId,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Signup Error: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>?> login(
    String email,
    String password,
  ) async {
    try {
      final r = await http
          .post(
            _uri('/api/login'),
            headers: _headers,
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return null;
      if (r.body.isEmpty) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      final user = data['user'];
      final business = data['business'];
      if (user is Map<String, dynamic> && business is Map<String, dynamic>) {
        return {
          'user': {
            'id': user['id'],
            'email': user['email'],
            'name': user['name'],
            'min_role': user['min_role'] ?? 3,
          },
          'business': {
            'id': business['id'],
            'name': business['name'],
            'currency': business['currency'],
          },
        };
      }
      return null;
    } on FormatException {
      debugPrint('Login Error: Invalid JSON response from server');
      return null;
    } catch (e) {
      debugPrint('Login Error: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getZBusinesses() async {
    try {
      final r = await http.get(_uri('/api/zbusinesses'), headers: _headers);
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get ZBusinesses Error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getUserBusinesses(
    dynamic email,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/user-businesses', {'email': email.toString()}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get User Businesses Error: $e');
      return [];
    }
  }

  static Future<bool> createBusiness(String name, dynamic email) async {
    try {
      final r = await http.post(
        _uri('/api/businesses'),
        headers: _headers,
        body: jsonEncode({'name': name, 'email': email.toString()}),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Create Business Error: $e');
      return false;
    }
  }

  static Future<List<String>> getCustomerGroupCodes() async {
    try {
      final r = await http.get(_uri('/api/customer-groups'), headers: _headers);
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => e.toString()).toList();
    } catch (e) {
      debugPrint('Get Customer Group Codes Error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getCustomers(int businessId) async {
    try {
      final r = await http.get(
        _uri('/api/customers', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Customers Error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getOrderCustomers(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/order-customers', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Order Customers Error: $e');
      return [];
    }
  }

  // Get next available xrow for a business (app-managed auto-increment)
  static Future<int?> getNextCustomerXrow(int businessId) async {
    try {
      final r = await http.get(
        _uri('/api/customers/next-xrow', {'businessId': businessId.toString()}),
        headers: _headers,
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        return data['nextXrow'] as int?;
      }
      return null;
    } catch (e) {
      debugPrint('Get Next Xrow Error: $e');
      return null;
    }
  }

  static Future<bool> addCustomer(
    int businessId,
    String name,
    String phone,
    String address,
    String lat,
    String lon,
    String rad,
    String group, {
    String status = 'Active',
    String? email,
    String xdealertype = 'Retail',
    String? xdealer,
  }) async {
    try {
      // Get next xrow from server
      final nextXrow = await getNextCustomerXrow(businessId);
      if (nextXrow == null) {
        debugPrint('Failed to get next xrow');
        return false;
      }

      final r = await http.post(
        _uri('/api/customers'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'xrow': nextXrow,
          'name': name,
          'phone': phone,
          'address': address,
          'lat': lat,
          'lon': lon,
          'rad': rad,
          'group': group,
          'status': status,
          'email': email,
          'xdealertype': xdealertype,
          'xdealer': xdealer,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Add Customer Error: $e');
      return false;
    }
  }

  static Future<bool> updateCustomer(
    int businessId,
    int xrow, {
    String? name,
    String? phone,
    String? address,
    String? lat,
    String? lon,
    String? rad,
    String? group,
    String? status,
    String? email,
    String? xdealertype,
    String? xdealer,
  }) async {
    try {
      final body = <String, dynamic>{'businessId': businessId, 'xrow': xrow};
      if (name != null) body['name'] = name;
      if (phone != null) body['phone'] = phone;
      if (address != null) body['address'] = address;
      if (lat != null) body['lat'] = lat;
      if (lon != null) body['lon'] = lon;
      if (rad != null) body['rad'] = rad;
      if (group != null) body['group'] = group;
      if (status != null) body['status'] = status;
      if (email != null) body['email'] = email;
      if (xdealertype != null) body['xdealertype'] = xdealertype;
      if (xdealer != null) body['xdealer'] = xdealer;

      final r = await http.patch(
        _uri('/api/customers'),
        headers: _headers,
        body: jsonEncode(body),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Update Customer Error: $e');
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> getProducts(int businessId) async {
    try {
      final r = await http.get(
        _uri('/api/products', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Products Error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getProductsMultiBusiness(
    List<int> businessIds,
  ) async {
    try {
      final allProducts = <Map<String, dynamic>>[];
      for (final businessId in businessIds) {
        final r = await http.get(
          _uri('/api/products', {'businessId': '$businessId'}),
          headers: _headers,
        );
        if (r.statusCode == 200) {
          final list = jsonDecode(r.body) as List<dynamic>;
          final products = list.map((e) {
            final product = Map<String, dynamic>.from(e as Map);
            product['businessId'] = businessId;
            product['businessLabel'] = businessId == AppConfig.zidMollaSalt
                ? 'Salt'
                : businessId == AppConfig.zidMollaAgro
                ? 'Agro'
                : '';
            return product;
          }).toList();
          allProducts.addAll(products);
        }
      }
      return allProducts;
    } catch (e) {
      debugPrint('Get Products Multi Business Error: $e');
      return [];
    }
  }

  static Future<bool> addProduct(
    int businessId,
    String name,
    double price,
    int stock,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/products'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'name': name,
          'price': price,
          'stock': stock,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Add Product Error: $e');
      return false;
    }
  }

  static Future<String?> createOrder(
    int businessId,
    String customerId,
    double totalAmount,
    List<Map<String, dynamic>> items, {
    String? email,
    String? xtype,
    String? xmastime,
  }) async {
    try {
      final r = await http.post(
        _uri('/api/orders'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'customerId': customerId,
          'totalAmount': totalAmount,
          'email': email,
          'xtype': xtype,
          'xmastime': xmastime,
          'items': items
              .map(
                (i) => {
                  'product_id': i['product_id'],
                  'quantity': i['quantity'],
                  'price': i['price'] is String
                      ? double.tryParse(i['price'] as String) ?? i['price']
                      : i['price'],
                },
              )
              .toList(),
        }),
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      final orderId = data['orderId']?.toString();
      return orderId;
    } catch (e) {
      debugPrint('Create Order Error: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getOrders(
    int businessId, {
    String? xtype,
    int? limit,
    int? offset,
    String? email,
  }) async {
    try {
      final query = <String, String>{'businessId': '$businessId'};
      if (xtype != null && xtype.isNotEmpty) {
        query['xtype'] = xtype;
      }
      if (limit != null) {
        query['limit'] = '$limit';
      }
      if (offset != null) {
        query['offset'] = '$offset';
      }
      if (email != null && email.isNotEmpty) {
        query['email'] = email;
      }
      final r = await http.get(_uri('/api/orders', query), headers: _headers);
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Orders Error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getOrderItems(
    int businessId,
    String orderId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/order-items', {
          'businessId': '$businessId',
          'orderId': orderId,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Order Items Error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> checkFreeItem(
    int businessId,
    String itemCode,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/commission/free-item', {
          'businessId': '$businessId',
          'itemCode': itemCode,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Check Free Item Error: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getCommissionInfo(
    int businessId,
    String itemCode, {
    String? salesType,
    String? customerId,
  }) async {
    try {
      final query = <String, String>{
        'businessId': '$businessId',
        'itemCode': itemCode,
      };
      if (salesType != null && salesType.isNotEmpty) {
        query['salesType'] = salesType;
      }
      if (customerId != null && customerId.isNotEmpty) {
        query['customerId'] = customerId;
      }
      final r = await http.get(
        _uri('/api/commission/info', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get Commission Info Error: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getDeliveries(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/deliveries', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Deliveries Error: $e');
      return [];
    }
  }

  static Future<bool> createDelivery(int orderId) async {
    try {
      final r = await http.post(
        _uri('/api/deliveries'),
        headers: _headers,
        body: jsonEncode({'orderId': orderId}),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Create Delivery Error: $e');
      return false;
    }
  }

  static Future<bool> updateDeliveryStatus(
    int deliveryId,
    int orderId,
    String status,
  ) async {
    try {
      final r = await http.patch(
        _uri('/api/deliveries/status'),
        headers: _headers,
        body: jsonEncode({
          'deliveryId': deliveryId,
          'orderId': orderId,
          'status': status,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Update Delivery Status Error: $e');
      return false;
    }
  }

  /// Get dealer deliveries from opdor where xstatus='' and xflagdor='Confirmed'
  static Future<List<Map<String, dynamic>>> getDealerDeliveries(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/dealer-deliveries', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Dealer Deliveries Error: $e');
      return [];
    }
  }

  /// Confirm a dealer delivery by updating xstatus='Confirmed' in opdor
  static Future<bool> confirmDealerDelivery(
    int businessId,
    String xordernum,
    String xdornum,
  ) async {
    try {
      final r = await http.patch(
        _uri('/api/dealer-deliveries/confirm'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'xordernum': xordernum,
          'xdornum': xdornum,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Confirm Dealer Delivery Error: $e');
      return false;
    }
  }

  /// Get dealer delivery line items from opddtview
  static Future<List<Map<String, dynamic>>> getDealerDeliveryDetails(
    int businessId,
    String xdornum,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/dealer-deliveries/detail', {
          'businessId': '$businessId',
          'xdornum': xdornum,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Dealer Delivery Details Error: $e');
      return [];
    }
  }

  /// Get retail deliveries from opcounter table
  static Future<List<Map<String, dynamic>>> getRetailDeliveries(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/retail-deliveries', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Retail Deliveries Error: $e');
      return [];
    }
  }

  /// Get retail delivery line items from opcounterdt table joined with caitem
  static Future<List<Map<String, dynamic>>> getRetailDeliveryDetails(
    int businessId,
    String xcounternum,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/retail-deliveries/detail', {
          'businessId': '$businessId',
          'xcounternum': xcounternum,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Retail Delivery Details Error: $e');
      return [];
    }
  }

  /// Check dealer stock for a given item and warehouse
  static Future<double> checkDealerStock(
    int businessId,
    String xwh,
    String xitem,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/dealer-stock', {
          'businessId': '$businessId',
          'xwh': xwh,
          'xitem': xitem,
        }),
        headers: _headers,
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        return (data['stock'] as num?)?.toDouble() ?? 0.0;
      }
      return 0.0;
    } catch (e) {
      debugPrint('Check Dealer Stock Error: $e');
      return 0.0;
    }
  }

  /// Get dealers (customers with gcus = 'Dealer') for a business
  static Future<List<Map<String, dynamic>>> getDealers(int businessId) async {
    try {
      final r = await http.get(
        _uri('/api/dealers', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Dealers Error: $e');
      return [];
    }
  }

  /// Get dealer stock status for a dealer with item range
  static Future<List<Map<String, dynamic>>> getDealerStockStatus(
    int businessId,
    String xwh,
    String xitemFrom,
    String xitemTo,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/dealer-stock-status', {
          'businessId': '$businessId',
          'xwh': xwh,
          'xitemFrom': xitemFrom,
          'xitemTo': xitemTo,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Dealer Stock Status Error: $e');
      return [];
    }
  }

  /// Allocate retail stock from dealer location
  static Future<bool> allocateRetailStock(
    int businessId,
    String xwh,
    String xitem,
    double qty,
    double value,
    String xdocnum,
    int xdocrow,
    String xparty,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/retail-deliveries/allocate'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'xwh': xwh,
          'xitem': xitem,
          'qty': qty,
          'value': value,
          'xdocnum': xdocnum,
          'xdocrow': xdocrow,
          'xparty': xparty,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Allocate Retail Stock Error: $e');
      return false;
    }
  }

  /// Pick all retail items in a single transaction
  static Future<String?> pickAllRetailItems(
    int businessId,
    String xcounternum,
    String xparty,
    List<Map<String, dynamic>> items,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/retail-deliveries/pick-all'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'xcounternum': xcounternum,
          'xparty': xparty,
          'items': items,
        }),
      );
      if (r.statusCode == 200) {
        return null; // Success
      } else {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        return data['error']?.toString() ?? 'Failed to pick all items';
      }
    } catch (e) {
      debugPrint('Pick All Error: $e');
      return 'Network error: $e';
    }
  }

  /// Confirm/deliver a retail order
  static Future<bool> confirmRetailDelivery(
    int businessId,
    String xcounternum, {
    String? xwh,
  }) async {
    try {
      final r = await http.post(
        _uri('/api/retail-deliveries/confirm'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'xcounternum': xcounternum,
          'xwh': xwh,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Confirm Retail Delivery Error: $e');
      return false;
    }
  }

  /// Invoice a confirmed retail order
  static Future<Map<String, dynamic>?> invoiceRetailDelivery(
    int businessId,
    String xcounternum,
    String xcus,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/retail-deliveries/invoice'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'xcounternum': xcounternum,
          'xcus': xcus,
        }),
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        return data;
      }
      return null;
    } catch (e) {
      debugPrint('Invoice Retail Delivery Error: $e');
      return null;
    }
  }

  /// Get current GPS position
  static Future<Position?> getCurrentPosition() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('Location permissions are denied');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permissions are permanently denied');
        return null;
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
    } catch (e) {
      debugPrint('Get Current Position Error: $e');
      return null;
    }
  }

  static Future<String?> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.parse('https://nominatim.openstreetmap.org/reverse')
          .replace(
            queryParameters: {
              'format': 'json',
              'lat': latitude.toString(),
              'lon': longitude.toString(),
              'accept-language': 'en',
            },
          );
      final r = await http.get(uri, headers: {'User-Agent': 'MollaDMS/1.0'});
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data['display_name']?.toString();
    } catch (e) {
      debugPrint('Reverse Geocode Error: $e');
      return null;
    }
  }

  /// Calculate distance between two coordinates in meters using Haversine formula
  static double calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double earthRadius = 6371000; // meters
    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);
    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final double c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  static double _toRadians(double degree) {
    return degree * pi / 180;
  }

  /// Save visit to opvisit table
  static Future<bool> saveVisit(
    int businessId,
    String customerId,
    double latitude,
    double longitude,
    String xnote,
    String remarks, {
    String? email,
    String? startTime,
    String? xtype,
  }) async {
    try {
      final r = await http.post(
        _uri('/api/visits'),
        headers: _headers,
        body: jsonEncode({
          'businessId': businessId,
          'customerId': customerId,
          'latitude': latitude,
          'longitude': longitude,
          'xnote': xnote,
          'remarks': remarks,
          'email': email,
          'startTime': startTime,
          'xtype': xtype,
        }),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Save Visit Error: $e');
      return false;
    }
  }

  /// Get visits for a business
  static Future<List<Map<String, dynamic>>> getVisits(int businessId) async {
    try {
      final r = await http.get(
        _uri('/api/visits', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Visits Error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getDashboardSummary(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/dashboard/summary', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get Dashboard Summary Error: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getSalesData(
    int businessId, {
    String period = 'monthly',
    String? email,
  }) async {
    try {
      final query = <String, String>{
        'businessId': '$businessId',
        'period': period,
      };
      if (email != null && email.isNotEmpty) query['email'] = email;
      final r = await http.get(
        _uri('/api/dashboard/sales', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get Sales Data Error: $e');
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getCollectionData(
    int businessId, {
    String period = 'monthly',
  }) async {
    try {
      final r = await http.get(
        _uri('/api/dashboard/collections', {
          'businessId': '$businessId',
          'period': period,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get Collection Data Error: $e');
      return null;
    }
  }

  /// Get visit reasons from xcodes (xtype='Reason')
  static Future<List<Map<String, dynamic>>> getVisitReasons(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/visit-reasons', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Visit Reasons Error: $e');
      return [];
    }
  }

  /// Get distinct collection customers from both businesses
  static Future<List<Map<String, dynamic>>> getCollectionCustomers() async {
    try {
      final r = await http.get(
        _uri('/api/collection/customers'),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Collection Customers Error: $e');
      return [];
    }
  }

  /// Get active bank accounts from both businesses
  static Future<List<Map<String, dynamic>>> getCollectionBanks() async {
    try {
      final r = await http.get(
        _uri('/api/collection/banks'),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Collection Banks Error: $e');
      return [];
    }
  }

  /// Get unpaid invoices for a customer from both businesses using FIFO calculation on backend
  static Future<List<Map<String, dynamic>>> getUnpaidInvoices(
    String xcus,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/collection/unpaid-invoices', {'xcus': xcus}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Unpaid Invoices Error: $e');
      return [];
    }
  }

  /// Submit a collection entry
  static Future<bool> submitCollection(Map<String, dynamic> data) async {
    try {
      final r = await http.post(
        _uri('/api/collection/submit'),
        headers: _headers,
        body: jsonEncode(data),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Submit Collection Error: $e');
      return false;
    }
  }

  /// Get dealer collections submitted from the mobile app
  static Future<List<Map<String, dynamic>>> getDealerCollections({
    int? zid,
  }) async {
    try {
      final query = <String, String>{};
      if (zid != null) query['zid'] = '$zid';
      final r = await http.get(
        _uri('/api/dealer-collection/list', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Dealer Collections Error: $e');
      return [];
    }
  }

  /// Submit a dealer collection entry (opcusrec)
  static Future<bool> submitDealerCollection(Map<String, dynamic> data) async {
    try {
      final r = await http.post(
        _uri('/api/dealer-collection/submit'),
        headers: _headers,
        body: jsonEncode(data),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Submit Dealer Collection Error: $e');
      return false;
    }
  }

  /// Get dealer collection record from opcusrec
  static Future<Map<String, dynamic>?> getDealerCollectionDetails(
    int zid,
    String xrecnum,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/dealer-collection/detail', {
          'zid': '$zid',
          'xrecnum': xrecnum,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body);
      if (data is Map<String, dynamic>) return data;
      return null;
    } catch (e) {
      debugPrint('Get Dealer Collection Details Error: $e');
      return null;
    }
  }

  /// Get leave codes from xcodes (xtype = 'Leave Code')
  static Future<List<Map<String, dynamic>>> getLeaveCodes(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/leave-codes', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Leave Codes Error: $e');
      return [];
    }
  }

  /// List leave applications for the logged-in employee
  static Future<List<Map<String, dynamic>>> getLeaveApplications({
    required int businessId,
    String? email,
  }) async {
    try {
      final query = <String, String>{'businessId': '$businessId'};
      if (email != null && email.isNotEmpty) query['email'] = email;
      final r = await http.get(
        _uri('/api/leave/list', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Leave Applications Error: $e');
      return [];
    }
  }

  /// Submit a leave application (lmtrn)
  static Future<bool> submitLeaveApplication(Map<String, dynamic> data) async {
    try {
      final r = await http.post(
        _uri('/api/leave/submit'),
        headers: _headers,
        body: jsonEncode(data),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Submit Leave Application Error: $e');
      return false;
    }
  }

  /// List open leave applications for supervisor recommendation
  static Future<List<Map<String, dynamic>>> getLeaveRecommendList({
    required int businessId,
    required String email,
  }) async {
    try {
      final r = await http.get(
        _uri('/api/leave/recommend/list', {
          'businessId': '$businessId',
          'email': email,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Leave Recommend List Error: $e');
      return [];
    }
  }

  /// List recommended leave applications for sanction authority
  static Future<List<Map<String, dynamic>>> getLeaveSanctionList({
    required int businessId,
    required String email,
  }) async {
    try {
      final r = await http.get(
        _uri('/api/leave/sanction/list', {
          'businessId': '$businessId',
          'email': email,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Leave Sanction List Error: $e');
      return [];
    }
  }

  /// Recommend or deny a leave application (supervisor)
  static Future<Map<String, dynamic>?> processLeaveRecommend(
    Map<String, dynamic> data,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/leave/recommend'),
        headers: _headers,
        body: jsonEncode(data),
      );
      if (r.statusCode != 200) {
        try {
          final err = jsonDecode(r.body) as Map<String, dynamic>;
          return {'ok': false, 'error': err['error'] ?? 'Action failed'};
        } catch (_) {
          return {'ok': false, 'error': 'Action failed'};
        }
      }
      final result = jsonDecode(r.body) as Map<String, dynamic>;
      return {'ok': true, ...result};
    } catch (e) {
      debugPrint('Process Leave Recommend Error: $e');
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// Approve or deny a leave application (sanction authority)
  static Future<Map<String, dynamic>?> processLeaveSanction(
    Map<String, dynamic> data,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/leave/sanction'),
        headers: _headers,
        body: jsonEncode(data),
      );
      if (r.statusCode != 200) {
        try {
          final err = jsonDecode(r.body) as Map<String, dynamic>;
          return {'ok': false, 'error': err['error'] ?? 'Action failed'};
        } catch (_) {
          return {'ok': false, 'error': 'Action failed'};
        }
      }
      final result = jsonDecode(r.body) as Map<String, dynamic>;
      return {'ok': true, ...result};
    } catch (e) {
      debugPrint('Process Leave Sanction Error: $e');
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// Get employee shift from premp.xshift with pratdt schedule details
  static Future<Map<String, dynamic>?> getEmployeeShift({
    required int businessId,
    required String email,
  }) async {
    try {
      final r = await http.get(
        _uri('/api/attendance/employee-shift', {
          'businessId': '$businessId',
          'email': email,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    } catch (e) {
      debugPrint('Get Employee Shift Error: $e');
      return null;
    }
  }

  /// Get expense categories from xcodes (xtype = 'Expense Category')
  static Future<List<Map<String, dynamic>>> getExpenseCategories(
    int businessId,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/expense-categories', {'businessId': '$businessId'}),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Expense Categories Error: $e');
      return [];
    }
  }

  /// List expense claims from ertrn for the logged-in employee
  static Future<Map<String, dynamic>> getExpenseClaims({
    required int businessId,
    String? email,
    int? limit,
    int? offset,
  }) async {
    try {
      final query = <String, String>{'businessId': '$businessId'};
      if (email != null && email.isNotEmpty) query['email'] = email;
      if (limit != null) query['limit'] = '$limit';
      if (offset != null) query['offset'] = '$offset';
      final r = await http.get(
        _uri('/api/expense-claims', query),
        headers: _headers,
      );
      if (r.statusCode != 200) {
        return {
          'data': [],
          'total': 0,
          'limit': limit ?? 15,
          'offset': offset ?? 0,
        };
      }
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get Expense Claims Error: $e');
      return {
        'data': [],
        'total': 0,
        'limit': limit ?? 15,
        'offset': offset ?? 0,
      };
    }
  }

  /// Create a new expense claim in ertrn
  static Future<String?> createExpenseClaim(Map<String, dynamic> data) async {
    try {
      final r = await http.post(
        _uri('/api/expense-claims'),
        headers: _headers,
        body: jsonEncode(data),
      );
      if (r.statusCode != 200) return null;
      final result = jsonDecode(r.body) as Map<String, dynamic>;
      return result['xertrn']?.toString();
    } catch (e) {
      debugPrint('Create Expense Claim Error: $e');
      return null;
    }
  }

  /// Get expense claim details from ertrndt for a specific xertrn
  static Future<List<Map<String, dynamic>>> getExpenseClaimDetails(
    int businessId,
    String xertrn,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/expense-claims/details', {
          'businessId': '$businessId',
          'xertrn': xertrn,
        }),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Expense Claim Details Error: $e');
      return [];
    }
  }

  /// List journey tracks from journeytrack for a business
  static Future<Map<String, dynamic>> getJourneyTracks({
    required int businessId,
    int? limit,
    int? offset,
  }) async {
    try {
      final query = <String, String>{
        'businessId': '$businessId',
        if (limit != null) 'limit': '$limit',
        if (offset != null) 'offset': '$offset',
      };
      final r = await http.get(
        _uri('/api/journey-tracks', query),
        headers: _headers,
      );
      if (r.statusCode != 200) {
        return {
          'data': [],
          'total': 0,
          'limit': limit ?? 15,
          'offset': offset ?? 0,
        };
      }
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get Journey Tracks Error: $e');
      return {
        'data': [],
        'total': 0,
        'limit': limit ?? 15,
        'offset': offset ?? 0,
      };
    }
  }

  /// Start a journey track
  static Future<Map<String, dynamic>> startJourneyTrack({
    required int businessId,
    required String xemail,
    required String xstr01,
    required String xstr02,
    required String znote,
    String? xh101,
  }) async {
    try {
      final payload = <String, dynamic>{
        'businessId': businessId,
        'xemail': xemail,
        'xstr01': xstr01,
        'xstr02': xstr02,
        'znote': znote,
      };
      if (xh101 != null) payload['xh101'] = xh101;
      final r = await http.post(
        _uri('/api/journey-tracks/start'),
        headers: _headers,
        body: jsonEncode(payload),
      );
      if (r.statusCode != 200) {
        return {
          'error': jsonDecode(r.body)['error'] ?? 'Failed to start journey',
        };
      }
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Start Journey Track Error: $e');
      return {'error': e.toString()};
    }
  }

  /// Stop a journey track
  static Future<Map<String, dynamic>> stopJourneyTrack({
    required int businessId,
    required String xtrnnum,
    required String xemail,
    required String xh102,
    required String xstr03,
    required String xstr04,
    required String xnote,
    required String xvalue01,
  }) async {
    try {
      final payload = <String, dynamic>{
        'businessId': businessId,
        'xtrnnum': xtrnnum,
        'xemail': xemail,
        'xh102': xh102,
        'xstr03': xstr03,
        'xstr04': xstr04,
        'xnote': xnote,
        'xvalue01': xvalue01,
      };
      final r = await http.post(
        _uri('/api/journey-tracks/stop'),
        headers: _headers,
        body: jsonEncode(payload),
      );
      if (r.statusCode != 200) {
        return {
          'error': jsonDecode(r.body)['error'] ?? 'Failed to stop journey',
        };
      }
      return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Stop Journey Track Error: $e');
      return {'error': e.toString()};
    }
  }

  /// Add a detail line to an expense claim in ertrndt
  static Future<bool> createExpenseClaimDetail(
    Map<String, dynamic> data,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/expense-claims/details'),
        headers: _headers,
        body: jsonEncode(data),
      );
      return r.statusCode == 200;
    } catch (e) {
      debugPrint('Create Expense Claim Detail Error: $e');
      return false;
    }
  }

  /// Get journey tracks for dropdown selection
  static Future<List<Map<String, dynamic>>> getJourneyTracksForSelection({
    required int businessId,
  }) async {
    try {
      final result = await getJourneyTracks(businessId: businessId, limit: 100);
      final list = result['data'] as List<dynamic>? ?? [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Journey Tracks For Selection Error: $e');
      return [];
    }
  }

  /// Get attendance location setups from hrrematdset (employee first, then location)
  static Future<List<Map<String, dynamic>>> getAttendanceSetup({
    required int businessId,
    String? email,
  }) async {
    try {
      final query = <String, String>{'businessId': '$businessId'};
      if (email != null && email.isNotEmpty) query['email'] = email;
      final r = await http.get(
        _uri('/api/attendance/setup', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Attendance Setup Error: $e');
      return [];
    }
  }

  /// List attendance records for the logged-in employee
  static Future<List<Map<String, dynamic>>> getAttendanceRecords({
    required int businessId,
    String? email,
  }) async {
    try {
      final query = <String, String>{'businessId': '$businessId'};
      if (email != null && email.isNotEmpty) query['email'] = email;
      final r = await http.get(
        _uri('/api/attendance/list', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Attendance Records Error: $e');
      return [];
    }
  }

  /// Submit attendance check-in (pratd). Returns result map or null on failure.
  static Future<Map<String, dynamic>?> submitAttendanceCheckIn(
    Map<String, dynamic> data,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/attendance/check-in'),
        headers: _headers,
        body: jsonEncode(data),
      );
      if (r.statusCode != 200) {
        try {
          final err = jsonDecode(r.body) as Map<String, dynamic>;
          return {'ok': false, 'error': err['error'] ?? 'Check-in failed'};
        } catch (_) {
          return {'ok': false, 'error': 'Check-in failed'};
        }
      }
      final result = jsonDecode(r.body) as Map<String, dynamic>;
      return {'ok': true, ...result};
    } catch (e) {
      debugPrint('Submit Attendance Check-In Error: $e');
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// Submit attendance check-out (pratd). Returns result map or null on failure.
  static Future<Map<String, dynamic>?> submitAttendanceCheckOut(
    Map<String, dynamic> data,
  ) async {
    try {
      final r = await http.post(
        _uri('/api/attendance/check-out'),
        headers: _headers,
        body: jsonEncode(data),
      );
      if (r.statusCode != 200) {
        try {
          final err = jsonDecode(r.body) as Map<String, dynamic>;
          return {'ok': false, 'error': err['error'] ?? 'Check-out failed'};
        } catch (_) {
          return {'ok': false, 'error': 'Check-out failed'};
        }
      }
      final result = jsonDecode(r.body) as Map<String, dynamic>;
      return {'ok': true, ...result};
    } catch (e) {
      debugPrint('Submit Attendance Check-Out Error: $e');
      return {'ok': false, 'error': e.toString()};
    }
  }

  /// Insert attendance dummy record (pratdummy). Returns true on success, false on failure.
  static Future<bool> submitPratdummy(Map<String, dynamic> data) async {
    try {
      final r = await http.post(
        _uri('/api/attendance/pratdummy'),
        headers: _headers,
        body: jsonEncode(data),
      );
      if (r.statusCode != 200) {
        debugPrint('Submit Pratdummy Error: HTTP ${r.statusCode}');
        return false;
      }
      final result = jsonDecode(r.body) as Map<String, dynamic>;
      return result['ok'] == true;
    } catch (e) {
      debugPrint('Submit Pratdummy Error: $e');
      return false;
    }
  }

  static Future<String?> getEmployeeIdByEmail(
    int businessId,
    String email,
  ) async {
    try {
      final r = await http.get(
        _uri('/api/employees/id-by-email', {
          'businessId': '$businessId',
          'email': email,
        }),
        headers: _headers,
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        return data['xempnum']?.toString();
      }
      return null;
    } catch (e) {
      debugPrint('Get Employee ID Error: $e');
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getRoutePlans(
    int businessId,
    String xsrid,
    String? xdate,
  ) async {
    try {
      final query = <String, String>{
        'businessId': '$businessId',
        'xsrid': xsrid,
      };
      if (xdate != null && xdate.isNotEmpty) {
        query['xdate'] = xdate;
      }
      final r = await http.get(
        _uri('/api/routeplans', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Route Plans Error: $e');
      return [];
    }
  }

  static Future<List<Map<String, dynamic>>> getRoutePlanDetails(
    int businessId,
    String xplanno,
  ) async {
    try {
      final query = <String, String>{
        'businessId': '$businessId',
        'xplanno': xplanno,
      };
      final r = await http.get(
        _uri('/api/routeplans/detail', query),
        headers: _headers,
      );
      debugPrint(
        'RoutePlan detail API: status=${r.statusCode}, body=${r.body}',
      );
      if (r.statusCode != 200) return [];
      final list = jsonDecode(r.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      debugPrint('Get Route Plan Details Error: $e');
      return [];
    }
  }

  static Future<Map<String, dynamic>?> getMyRoutePlanDetail({
    required String email,
    required String date,
    required int zid,
    required int hrmstZid,
  }) async {
    try {
      final query = <String, String>{
        'email': email,
        'xdate': date,
        'zid': zid.toString(),
        'hrmstZid': hrmstZid.toString(),
      };
      final r = await http.get(
        _uri('/api/routeplans/my-detail', query),
        headers: _headers,
      );
      if (r.statusCode != 200) return null;
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      debugPrint('Get My Route Plan Detail Error: $e');
      return null;
    }
  }

  /// Validate current position against attendance setups (employee priority first)
  static Map<String, dynamic>? findMatchingAttendanceSetup(
    double lat,
    double lon,
    List<Map<String, dynamic>> setups,
  ) {
    for (final setup in setups) {
      final setupLat = (setup['lat'] as num?)?.toDouble();
      final setupLon = (setup['lon'] as num?)?.toDouble();
      final radius = (setup['radius'] as num?)?.toDouble();
      if (setupLat == null || setupLon == null || radius == null) continue;
      final distance = calculateDistance(lat, lon, setupLat, setupLon);
      if (distance <= radius) {
        return {...setup, 'distance': distance};
      }
    }
    return null;
  }
}
