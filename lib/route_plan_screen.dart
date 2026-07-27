import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import 'widgets/common_app_bar.dart';
import 'widgets/info_row.dart';
import 'utils/common_utils.dart';

class RoutePlanScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const RoutePlanScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<RoutePlanScreen> createState() => _RoutePlanScreenState();
}

class _RoutePlanScreenState extends State<RoutePlanScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  DateTime? _selectedDate;
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _filterController = TextEditingController();
  Map<String, dynamic>? _plan;
  List<Map<String, dynamic>> _shops = [];
  List<Map<String, dynamic>> _filteredShops = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _dateController.text =
        '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';
    _filterController.addListener(_applyFilter);
    _loadMyRoutePlan();
  }

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  void _applyFilter() {
    final query = _filterController.text.toLowerCase().trim();
    setState(() {
      if (query.isEmpty) {
        _filteredShops = List.from(_shops);
      } else {
        _filteredShops = _shops.where((shop) {
          final shopNo = (shop['xcus'] ?? '').toString().toLowerCase();
          final shopName = (shop['xshopname'] ?? '').toString().toLowerCase();
          final shopAddress = (shop['xshopaddress'] ?? '').toString().toLowerCase();
          final phone = (shop['xphone'] ?? '').toString().toLowerCase();
          final shopType = (shop['xshoptype'] ?? '').toString().toLowerCase();
          final status = (shop['xmastatus'] ?? '').toString().toLowerCase();
          return shopNo.contains(query) ||
              shopName.contains(query) ||
              shopAddress.contains(query) ||
              phone.contains(query) ||
              shopType.contains(query) ||
              status.contains(query);
        }).toList();
      }
    });
  }

  Future<void> _loadMyRoutePlan() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final email = widget.user['email']?.toString() ?? '';
    if (email.isEmpty) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      return;
    }

    final dateStr = _selectedDate == null
        ? null
        : '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';

    if (dateStr == null) {
      if (!mounted) return;
      setState(() {
        _plan = null;
        _shops = [];
        _filteredShops = [];
        _isLoading = false;
      });
      return;
    }

    Map<String, dynamic>? result;
    for (final zid in [AppConfig.zidMollaSalt, AppConfig.zidMollaAgro]) {
      final r = await DbHelper.getMyRoutePlanDetail(
        email: email,
        date: dateStr,
        zid: zid,
        hrmstZid: AppConfig.zidMollaSalt,
      );
      final rOk = r != null ? 'ok' : 'null';
      final planOk = r?['plan'] != null ? 'yes' : 'no';
      debugPrint('RoutePlan my-detail zid=$zid result=$rOk plan=$planOk shops=${r?['shops']?.length}');
      if (r != null && r['plan'] != null) {
        final plan = Map<String, dynamic>.from(r['plan'] as Map);
        final flag = (plan['xflag'] ?? '').toString().toLowerCase();
        if (flag == 'approved') {
          result = r;
          break;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      if (result != null && result['plan'] != null) {
        _plan = Map<String, dynamic>.from(result['plan'] as Map);
        final rawShops = result['shops'];
        if (rawShops is List) {
          _shops = rawShops
              .map((s) => Map<String, dynamic>.from(s as Map))
              .toList();
        } else {
          _shops = [];
        }
      } else {
        _plan = null;
        _shops = [];
      }
      _filteredShops = List.from(_shops);
      _isLoading = false;
    });
  }

  void _applyDateFilter() async {
    _filterController.clear();
    await _loadMyRoutePlan();
  }

  void _clearDateFilter() {
    setState(() {
      _selectedDate = DateTime.now();
      _dateController.text =
          '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';
    });
    _filterController.clear();
    _loadMyRoutePlan();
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
        title: 'Route Plan',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        extraActions: [
          IconButton(
            onPressed: _loadMyRoutePlan,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: TextField(
                controller: _dateController,
                readOnly: true,
                decoration: InputDecoration(
                  hintText: 'Select date...',
                  prefixIcon: const Icon(Icons.calendar_today_outlined, color: primaryColor),
                  suffixIcon: _dateController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, color: subtitleColor),
                          onPressed: _clearDateFilter,
                        )
                      : null,
                  filled: true,
                  fillColor: surfaceColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (picked == null) return;
                  setState(() {
                    _selectedDate = picked;
                    _dateController.text =
                        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                  });
                  _applyDateFilter();
                },
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: primaryColor))
                  : _plan == null || _shops.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.route_outlined, size: 64, color: Color(0xFFD1D5DB)),
                              const SizedBox(height: 16),
                              Text(
                                _plan == null ? 'No route plan found for selected date' : 'No shops in route plan',
                                style: const TextStyle(color: subtitleColor, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                          children: [
                            Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _plan!['xplanno']?.toString() ?? '-',
                                      style: const TextStyle(color: titleColor, fontSize: 14, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 16),
                                    _buildInfoRow('Route Name', _plan!['xroutename']?.toString() ?? '-'),
                                    const SizedBox(height: 2),
                                    _buildInfoRow(
                                      'Representative',
                                      (_plan!['xfull']?.toString() ?? '').isNotEmpty
                                          ? '${_plan!['xfull']} (${_plan!['xsrid']?.toString() ?? ''})'
                                          : '-',
                                    ),
                                    const SizedBox(height: 2),
                                    _buildInfoRow(
                                      'Date',
                                      _plan!['xdate'] != null
                                          ? (() {
                                              try {
                                                return '${CommonUtils.formatDate(_plan!['xdate'])} (${_plan!['xdayname']?.toString() ?? ''})';
                                              } on Exception {
                                                return _plan!['xdate']?.toString() ?? '-';
                                              }
                                            })()
                                          : '-',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                              child: Row(
                                children: [
                                  Text(
                                    _filteredShops.length < _shops.length
                                        ? 'Shops (${_filteredShops.length}/${_shops.length})'
                                        : 'Shops (${_shops.length})',
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: subtitleColor, letterSpacing: 0.3),
                                  ),
                                  const Spacer(),
                                  SizedBox(
                                    width: 220,
                                    child: TextField(
                                      controller: _filterController,
                                      decoration: InputDecoration(
                                        hintText: 'Search',
                                        prefixIcon: const Icon(Icons.search, color: primaryColor, size: 18),
                                        suffixIcon: _filterController.text.isNotEmpty
                                            ? IconButton(
                                                icon: const Icon(Icons.clear, color: subtitleColor, size: 16),
                                                onPressed: () => _filterController.clear(),
                                              )
                                            : null,
                                        filled: true,
                                        fillColor: surfaceColor,
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(8),
                                          borderSide: BorderSide.none,
                                        ),
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                        isDense: true,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ..._filteredShops.map((shop) {
                              final status = (shop['xmastatus'] ?? '').toString();
                              final shopNo = shop['xcus']?.toString() ?? '-';
                              final shopName = shop['xshopname']?.toString() ?? '';
                              final displayTitle = shopName.isNotEmpty ? shopName : shopNo;

                              return Card(
                                margin: const EdgeInsets.only(bottom: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              displayTitle,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                                color: titleColor,
                                              ),
                                            ),
                                          ),
                                          _buildStatusBadge(status),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      _buildInfoRow('Shop No', shopNo),
                                      const SizedBox(height: 0),
                                      if (shopName.isNotEmpty) ...[
                                        _buildInfoRow('Name', shopName),
                                        const SizedBox(height: 0),
                                      ],
                                      if ((shop['xshopaddress'] ?? '').toString().isNotEmpty) ...[
                                        _buildInfoRow('Address', shop['xshopaddress']?.toString() ?? '-'),
                                        const SizedBox(height: 0),
                                      ],
                                      if ((shop['xphone'] ?? '').toString().isNotEmpty) ...[
                                        _buildInfoRow('Phone', shop['xphone']?.toString() ?? '-'),
                                        const SizedBox(height: 0),
                                      ],
                                      _buildInfoRow('Type', shop['xshoptype']?.toString() ?? '-'),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    final normalizedStatus = status.trim();
    if (normalizedStatus.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFE0E0E0).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(5),
        ),
        child: const Text('-', style: TextStyle(fontSize: 11, color: Color(0xFF757575), fontWeight: FontWeight.w500)),
      );
    }

    final isVisited = normalizedStatus.toLowerCase() == 'visited';
    final displayText = isVisited ? 'Visited' : 'Pending';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isVisited ? const Color(0xFF4CAF50).withValues(alpha: 0.12) : const Color(0xFFFF9800).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: isVisited ? const Color(0xFF4CAF50).withValues(alpha: 0.7) : const Color(0xFFFF9800).withValues(alpha: 0.7),
          width: 0.5,
        ),
      ),
      child: Text(
        displayText,
        style: TextStyle(
          fontSize: 11,
          color: isVisited ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? valueColor}) {
    return InfoRow(
      padding: const EdgeInsets.symmetric(vertical: 4),
      label: label,
      value: value,
      labelWidth: 110,
      spacing: 3,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
