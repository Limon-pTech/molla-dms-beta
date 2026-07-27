import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'order_screen.dart';
import 'utils/common_utils.dart';
import 'visit_detail_screen.dart';
import 'config/app_config.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/common_app_bar.dart';
import 'widgets/info_row.dart';

class VisitListScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  const VisitListScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
  });

  @override
  State<VisitListScreen> createState() => _VisitListScreenState();
}

class _VisitListScreenState extends State<VisitListScreen> {
  List<Map<String, dynamic>> _visits = [];
  List<Map<String, dynamic>> _filteredVisits = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadVisits();
  }

  Future<void> _loadVisits() async {
    setState(() => _isLoading = true);
    // Fetch visits from both businesses (${AppConfig.zidMollaSalt} - Salt, ${AppConfig.zidMollaAgro} - Agro)
    final saltVisits = await DbHelper.getVisits(AppConfig.zidMollaSalt);
    final agroVisits = await DbHelper.getVisits(AppConfig.zidMollaAgro);
    final allVisits = [...saltVisits, ...agroVisits];
    // Sort by created_at descending
    allVisits.sort((a, b) {
      final aTime = a['created_at']?.toString() ?? '';
      final bTime = b['created_at']?.toString() ?? '';
      return bTime.compareTo(aTime);
    });
    setState(() {
      _visits = allVisits;
      _filteredVisits = allVisits;
      _isLoading = false;
    });
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredVisits = _visits.where((v) {
        final id = (v['xvisitnum'] ?? '').toString().toLowerCase();
        final customerId = (v['xcus'] ?? '').toString().toLowerCase();
        final customerName = (v['customer_name'] ?? '')
            .toString()
            .toLowerCase();
        return id.contains(query) ||
            customerId.contains(query) ||
            customerName.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _filteredVisits = _visits);
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const surfaceLowColor = Color(0xFFF6F3F4);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Visit List',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: false,
        extraActions: [
          IconButton(
            onPressed: _loadVisits,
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
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: surfaceLowColor),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => _applyFilters(),
                  decoration: InputDecoration(
                    hintText: 'Search by visit ID, customer ID or name...',
                    prefixIcon: const Icon(Icons.search, color: primaryColor),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: subtitleColor),
                            onPressed: _clearFilters,
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Visit List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredVisits.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No visits found',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_visits.isEmpty)
                            ElevatedButton(
                              onPressed: () async {
                                await Get.to(
                                  () => OrderScreen(
                                    businessId: widget.businessId,
                                    user: widget.user,
                                    business: widget.business,
                                  ),
                                );
                                _loadVisits();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                              ),
                              child: const Text('Create New Visit'),
                            ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                      itemCount: _filteredVisits.length,
                      itemBuilder: (context, index) {
                        final visit = _filteredVisits[index];
                        final businessId =
                            visit['zid'] as int? ?? widget.businessId;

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
                                    visit['xvisitnum']?.toString() ?? 'Unknown',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: titleColor,
                                    ),
                                  ),
                                ),
                                BusinessTypeBadge(zid: businessId),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                _buildInfoRow(
                                  'ID',
                                  visit['xcus']?.toString() ?? '-',
                                ),
                                if (visit['customer_name']
                                        ?.toString()
                                        .isNotEmpty ==
                                    true) ...[
                                  const SizedBox(height: 1),
                                  _buildInfoRow('Name', visit['customer_name']),
                                ],
                                if (visit['ztime'] != null) ...[
                                  const SizedBox(height: 1),
                                  _buildInfoRow(
                                    'Time',
                                    CommonUtils.formatDateTime(
                                      visit['ztime'].toString(),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            onTap: () {
                              final visitData = Map<String, dynamic>.from(
                                visit,
                              );
                              Get.to(
                                () => VisitDetailScreen(
                                  businessId: businessId,
                                  visit: visitData,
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
            ),
          );
          _loadVisits();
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
