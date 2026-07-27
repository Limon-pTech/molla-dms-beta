import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import 'expense_claim_screen.dart';
import '../widgets/common_app_bar.dart';
import 'utils/common_utils.dart';
import 'widgets/info_row.dart';
import 'widgets/status_badge.dart';

class ExpenseClaimListScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const ExpenseClaimListScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<ExpenseClaimListScreen> createState() => _ExpenseClaimListScreenState();
}

class _ExpenseClaimListScreenState extends State<ExpenseClaimListScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  List<Map<String, dynamic>> _claims = [];
  List<Map<String, dynamic>> _filteredClaims = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMoreClaims = true;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  static const int _pageSize = 15;
  int _currentOffset = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadClaims();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || !_hasMoreClaims) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll >= maxScroll - 200) {
      _loadMoreClaims();
    }
  }

  Future<void> _loadClaims({bool reset = true}) async {
    if (!mounted) return;
    if (reset) {
      setState(() => _isLoading = true);
      _currentOffset = 0;
      _hasMoreClaims = true;
    }

    final email = widget.user['email']?.toString() ?? '';
    final result = await DbHelper.getExpenseClaims(
      businessId: widget.businessId,
      email: email.isNotEmpty ? email : null,
      limit: _pageSize,
      offset: _currentOffset,
    );

    final data = List<Map<String, dynamic>>.from(result['data'] ?? []);

    if (!mounted) return;
    setState(() {
      if (reset) {
        _claims = data;
        _filteredClaims = data;
      } else {
        _claims.addAll(data);
        _filteredClaims.addAll(data);
      }
      _hasMoreClaims = data.length >= _pageSize;
      _currentOffset += data.length;
      _isLoading = false;
      _isLoadingMore = false;
    });
  }

  Future<void> _loadMoreClaims() async {
    if (_isLoadingMore || !_hasMoreClaims) return;
    setState(() => _isLoadingMore = true);
    await _loadClaims(reset: false);
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredClaims = _claims.where((c) {
        final xertrn = (c['xertrn'] ?? '').toString().toLowerCase();
        final xdesc = (c['xdesc'] ?? '').toString().toLowerCase();
        final xexpcat = (c['xexpcat'] ?? '').toString().toLowerCase();
        return xertrn.contains(query) || xdesc.contains(query) || xexpcat.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _filteredClaims = _claims;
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
        title: 'Expense Claim',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadClaims,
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
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search by number, description or category...',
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_filteredClaims.length}/${_claims.length} Claims',
                    style: const TextStyle(
                      color: subtitleColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredClaims.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.receipt_long_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _claims.isEmpty ? 'No expense claims found' : 'No matching claims',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_claims.isEmpty)
                            ElevatedButton(
                              onPressed: () async {
                                await Get.to(
                                  () => ExpenseClaimScreen(
                                    businessId: widget.businessId,
                                    user: widget.user,
                                    business: widget.business,
                                  ),
                                );
                                _loadClaims();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Create New Claim'),
                            ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount: _filteredClaims.length + (_isLoadingMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == _filteredClaims.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(
                              child: CircularProgressIndicator(color: primaryColor),
                            ),
                          );
                        }
                        final claim = _filteredClaims[index];
                        final status = (claim['xstatus'] ?? 'Open').toString();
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
                                    claim['xertrn']?.toString() ?? 'Unknown',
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
                                  'Category',
                                  claim['xexpcat']?.toString() ?? '-',
                                ),
                                if (claim['xdesc']?.toString().isNotEmpty == true) ...[
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Description',
                                    claim['xdesc']?.toString() ?? '-',
                                  ),
                                ],
                                if (claim['xdate'] != null) ...[
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Date',
                                    CommonUtils.formatDate(
                                      claim['xdate'].toString(),
                                    ),
                                  ),
                                ],
                                if (claim['xprime'] != null) ...[
                                  const SizedBox(height: 0),
                                  _buildInfoRow(
                                    'Amount',
                                    claim['xprime']?.toString() ?? '0',
                                  ),
                                ],
                              ],
                            ),
                            onTap: () {
                              Get.to(
                                () => ExpenseClaimScreen(
                                  businessId: widget.businessId,
                                  user: widget.user,
                                  business: widget.business,
                                  claim: claim,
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
            () => ExpenseClaimScreen(
              businessId: widget.businessId,
              user: widget.user,
              business: widget.business,
            ),
          );
          _loadClaims();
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
      labelWidth: 90,
      spacing: 3,
      valueFontWeight: FontWeight.w500,
      valueColor: valueColor,
    );
  }
}
