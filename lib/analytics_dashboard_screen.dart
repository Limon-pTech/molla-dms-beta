import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'api/api_config.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';

class AnalyticsDashboardScreen extends StatefulWidget {
  final dynamic businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const AnalyticsDashboardScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  int get _safeBusinessId {
    if (businessId is int) return businessId as int;
    if (businessId == null) return 0;
    return int.tryParse(businessId.toString()) ?? 0;
  }

  @override
  State<AnalyticsDashboardScreen> createState() => _AnalyticsDashboardScreenState();
}

class _AnalyticsDashboardScreenState extends State<AnalyticsDashboardScreen> {
  int _selectedZid = AppConfig.zidMollaSalt;
  Map<String, dynamic> _monthlySalesData = {'data': [], 'period': 'monthly'};
  Map<String, dynamic> _yearlySalesData = {'data': [], 'period': 'yearly'};
  Map<String, dynamic> _monthlyCollectionData = {
    'collectionTarget': 0,
    'collection': 0,
    'receivable': 0,
    'reserve': 0,
    'outstanding': 0,
    'period': 'monthly',
  };
  Map<String, dynamic> _yearlyCollectionData = {
    'collectionTarget': 0,
    'collection': 0,
    'receivable': 0,
    'reserve': 0,
    'outstanding': 0,
    'period': 'yearly',
  };
  bool _isLoading = true;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _selectedZid = widget._safeBusinessId;
    _loadAllData();
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  Future<void> _loadAllData() async {
    if (!mounted) return;
    final currentRequestId = ++_requestId;
    
    debugPrint('=== Loading data for business $_selectedZid, requestId: $currentRequestId ===');
    debugPrint('API Base URL: ${ApiConfig.resolvedBaseUrl}');
    setState(() => _isLoading = true);

    try {
      debugPrint('Fetching monthly sales...');
      final monthlySales = await DbHelper.getSalesData(_selectedZid, period: 'monthly', email: widget.user['email']?.toString());
      debugPrint('Monthly sales received: ${monthlySales != null}');
      if (monthlySales != null) {
        debugPrint('Monthly sales data: $monthlySales');
      }
      
      debugPrint('Fetching yearly sales...');
      final yearlySales = await DbHelper.getSalesData(_selectedZid, period: 'yearly', email: widget.user['email']?.toString());
      debugPrint('Yearly sales received: ${yearlySales != null}');
      if (yearlySales != null) {
        debugPrint('Yearly sales data: $yearlySales');
      }
      
      debugPrint('Fetching monthly collection...');
      final monthlyCollection = await DbHelper.getCollectionData(_selectedZid, period: 'monthly');
      debugPrint('Monthly collection received: ${monthlyCollection != null}');
      if (monthlyCollection != null) {
        debugPrint('Monthly collection data: $monthlyCollection');
      }
      
      debugPrint('Fetching yearly collection...');
      final yearlyCollection = await DbHelper.getCollectionData(_selectedZid, period: 'yearly');
      debugPrint('Yearly collection received: ${yearlyCollection != null}');
      if (yearlyCollection != null) {
        debugPrint('Yearly collection data: $yearlyCollection');
      }

      debugPrint('Checking if response is current: mounted=$mounted, currentRequestId=$currentRequestId, _requestId=$_requestId');
      // Only update if this is the latest request
      if (mounted && currentRequestId == _requestId) {
        debugPrint('Updating UI with new data');
        setState(() {
          _monthlySalesData = monthlySales ?? {'data': [], 'period': 'monthly'};
          _yearlySalesData = yearlySales ?? {'data': [], 'period': 'yearly'};
          _monthlyCollectionData = monthlyCollection ?? {
            'collectionTarget': 0,
            'collection': 0,
            'receivable': 0,
            'reserve': 0,
            'outstanding': 0,
            'period': 'monthly',
          };
          _yearlyCollectionData = yearlyCollection ?? {
            'collectionTarget': 0,
            'collection': 0,
            'receivable': 0,
            'reserve': 0,
            'outstanding': 0,
            'period': 'yearly',
          };
          _isLoading = false;
        });
      } else {
        debugPrint('Response is stale, ignoring');
      }
    } catch (e) {
      debugPrint('Error loading dashboard data: $e');
      debugPrint('Stack trace: ${StackTrace.current}');
      // Only update if this is the latest request
      if (mounted && currentRequestId == _requestId) {
        debugPrint('Setting loading to false after error');
        setState(() => _isLoading = false);
      }
    }
  }

  void _onBusinessChanged(int zid) {
    debugPrint('=== Business change requested: $_selectedZid -> $zid ===');
    if (zid == _selectedZid) {
      debugPrint('Same business, ignoring');
      return;
    }
    
    debugPrint('Clearing old data and loading new data');
    setState(() {
      _selectedZid = zid;
      _monthlySalesData = {'data': [], 'period': 'monthly'};
      _yearlySalesData = {'data': [], 'period': 'yearly'};
      _monthlyCollectionData = {
        'collectionTarget': 0,
        'collection': 0,
        'receivable': 0,
        'reserve': 0,
        'outstanding': 0,
        'period': 'monthly',
      };
      _yearlyCollectionData = {
        'collectionTarget': 0,
        'collection': 0,
        'receivable': 0,
        'reserve': 0,
        'outstanding': 0,
        'period': 'yearly',
      };
      _isLoading = true;
    });
    
    // Use a microtask to ensure setState completes before async call
    Future.microtask(() => _loadAllData());
  }

  String _formatCurrency(double amount) {
    try {
      final currency = (widget.business['currency'] ?? '').toString().trim();
      final symbol = AppConfig.getCurrencySymbol(currency.isEmpty ? null : currency);
      return '$symbol ${amount.toStringAsFixed(2)}';
    } catch (e) {
      debugPrint('Error formatting currency: $e');
      return 'BDT ${amount.toStringAsFixed(2)}';
    }
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    final selectedBusinessLabel = _selectedZid == AppConfig.zidMollaSalt ? 'Salt' : 'Agro';

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Analytics Dashboard',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadAllData,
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
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Business Tabs
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text(
                            'Salt',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        selected: _selectedZid == AppConfig.zidMollaSalt,
                        onSelected: (selected) {
                          if (selected) _onBusinessChanged(AppConfig.zidMollaSalt);
                        },
                        selectedColor: const Color(0xFF00649A).withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _selectedZid == AppConfig.zidMollaSalt ? const Color(0xFF00649A) : subtitleColor,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text(
                            'Agro',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        selected: _selectedZid == AppConfig.zidMollaAgro,
                        onSelected: (selected) {
                          if (selected) _onBusinessChanged(AppConfig.zidMollaAgro);
                        },
                        selectedColor: const Color(0xFF4CAF50).withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _selectedZid == AppConfig.zidMollaAgro ? const Color(0xFF4CAF50) : subtitleColor,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: _selectedZid == AppConfig.zidMollaSalt
                        ? const Color(0xFF00649A).withValues(alpha: 0.08)
                        : const Color(0xFF4CAF50).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.business_outlined,
                        size: 18,
                        color: _selectedZid == AppConfig.zidMollaSalt ? const Color(0xFF00649A) : const Color(0xFF4CAF50),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Selected Business: $selectedBusinessLabel',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _selectedZid == AppConfig.zidMollaSalt ? const Color(0xFF00649A) : const Color(0xFF4CAF50),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(color: primaryColor),
                    ),
                  )
                else ...[
                  // Component 1: Monthly Sales Target vs Achievement Header
                  _DashboardHeader(
                    title: 'Monthly Sales Target Vs Achievement',
                    color: const Color(0xFF6366F1),
                  ),
                  const SizedBox(height: 16),

                  // Component 2: Monthly Sales Table
                  _SalesTable(
                    salesData: _monthlySalesData['data'] ?? [],
                    currencySymbol: AppConfig.getCurrencySymbol((widget.business['currency'] ?? '').toString().trim()),
                  ),
                  const SizedBox(height: 32),

                  // Component 3: Two Cards Side by Side (Monthly Collection)
                  Row(
                    children: [
                      Expanded(
                        child: _InfoCard(
                          title: 'Monthly Collection Target',
                          amount: _formatCurrency((_monthlyCollectionData['collectionTarget'] ?? 0).toDouble()),
                          color: const Color(0xFF6366F1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoCard(
                          title: 'Monthly Collection',
                          amount: _formatCurrency((_monthlyCollectionData['collection'] ?? 0).toDouble()),
                          color: const Color(0xFF4CAF50),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  // Component 4: Financial Yearly Sales Target vs Achievement Header
                  _DashboardHeader(
                    title: 'Financially Yearly Sales Target Vs Achievement',
                    color: const Color(0xFF00649A),
                  ),
                  const SizedBox(height: 16),

                  // Component 5: Financial Yearly Sales Table
                  _SalesTable(
                    salesData: _yearlySalesData['data'] ?? [],
                    currencySymbol: AppConfig.getCurrencySymbol((widget.business['currency'] ?? '').toString().trim()),
                  ),
                  const SizedBox(height: 32),

                  // Component 6: Five Cards
                  Column(
                    children: [
                      // Row 1: Cards 1 and 2
                      Row(
                        children: [
                          Expanded(
                            child: _InfoCard(
                              title: 'Financial yearly Collection target',
                              amount: _formatCurrency((_yearlyCollectionData['collectionTarget'] ?? 0).toDouble()),
                              color: const Color(0xFF6366F1),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _InfoCard(
                              title: 'Financial yearly Collection',
                              amount: _formatCurrency((_yearlyCollectionData['collection'] ?? 0).toDouble()),
                              color: const Color(0xFF4CAF50),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Row 2: Cards 3 and 4
                      Row(
                        children: [
                          Expanded(
                            child: _InfoCard(
                              title: 'Total Receiveable',
                              amount: _formatCurrency((_yearlyCollectionData['receivable'] ?? 0).toDouble()),
                              color: const Color(0xFFFF9800),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _InfoCard(
                              title: 'Total Reserve',
                              amount: _formatCurrency((_yearlyCollectionData['reserve'] ?? 0).toDouble()),
                              color: const Color(0xFF2A9D8F),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Row 3: Card 5 (full width, centered)
                      SizedBox(
                        width: double.infinity,
                        child: _InfoCard(
                          title: 'Total Outstanding',
                          amount: _formatCurrency((_yearlyCollectionData['outstanding'] ?? 0).toDouble()),
                          color: const Color(0xFFE07A5F),
                          isCentered: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  final String title;
  final Color color;

  const _DashboardHeader({
    required this.title,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.analytics_outlined,
            color: Colors.white,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesTable extends StatelessWidget {
  final List<dynamic> salesData;
  final String currencySymbol;

  const _SalesTable({
    required this.salesData,
    required this.currencySymbol,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFFF6F3F4),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    'Item Category',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF323235),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Sales Target',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF323235),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Achievement',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF323235),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    'Achievement %',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF323235),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (salesData.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFF0EDEE), width: 1),
                ),
              ),
              child: const Row(
                children: [
                  Expanded(
                    child: Text(
                      '-',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF5F5F61),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '0.00',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF5F5F61),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '0.00',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF5F5F61),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '0.0%',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF5F5F61),
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            ...salesData.map((data) {
              final achievement = (data['achievement'] ?? 0).toDouble();
              final target = (data['target'] ?? 0).toDouble();
              final percentage = double.tryParse((data['percentage'] ?? 0).toString()) ?? 0.0;
              final isAchieved = percentage >= 100;

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Color(0xFFF0EDEE), width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        data['category']?.toString() ?? 'Uncategorized',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF323235),
                        ),
                      ),
                    ),
                     Expanded(
                       child: Text(
                         target.toStringAsFixed(2),
                         style: const TextStyle(
                           fontSize: 13,
                           fontWeight: FontWeight.w500,
                           color: Color(0xFF5F5F61),
                         ),
                       ),
                     ),
                     Expanded(
                       child: Text(
                         achievement.toStringAsFixed(2),
                         style: TextStyle(
                           fontSize: 13,
                           fontWeight: FontWeight.w600,
                           color: isAchieved ? const Color(0xFF4CAF50) : const Color(0xFF323235),
                         ),
                       ),
                     ),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isAchieved
                              ? const Color(0xFF4CAF50).withValues(alpha: 0.1)
                              : const Color(0xFFFF9800).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${percentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isAchieved ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;
  final bool isCentered;

  const _InfoCard({
    required this.title,
    required this.amount,
    required this.color,
    this.isCentered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: isCentered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          if (isCentered)
            Icon(
              Icons.trending_up_outlined,
              color: color,
              size: 28,
            )
          else
            Container(
              height: 36,
              width: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.trending_up_outlined,
                color: color,
                size: 20,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            amount,
            textAlign: isCentered ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: isCentered ? TextAlign.center : TextAlign.start,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5F5F61),
            ),
          ),
        ],
      ),
    );
  }
}