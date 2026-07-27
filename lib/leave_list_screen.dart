import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'leave_apply_screen.dart';
import 'dashboard_screen.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/status_badge.dart';

class LeaveListScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const LeaveListScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<LeaveListScreen> createState() => _LeaveListScreenState();
}

class _LeaveListScreenState extends State<LeaveListScreen> {
  List<Map<String, dynamic>> _applications = [];
  List<Map<String, dynamic>> _filteredApplications = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  int get _businessId {
    final id = widget.business['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '') ?? AppConfig.zidMollaSalt;
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadApplications();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadApplications() async {
    setState(() => _isLoading = true);
    final applications = await DbHelper.getLeaveApplications(
      businessId: _businessId,
      email: widget.user['email']?.toString(),
    );
    setState(() {
      _applications = applications;
      _filteredApplications = applications;
      _isLoading = false;
    });
  }

  void _applyFilters() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredApplications = _applications.where((a) {
        final code = (a['xcodeleave'] ?? '').toString().toLowerCase();
        final purpose = (a['xpurpose'] ?? '').toString().toLowerCase();
        final status = (a['xstatusleave'] ?? '').toString().toLowerCase();
        return code.contains(query) ||
            purpose.contains(query) ||
            status.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _filteredApplications = _applications);
  }

  Future<void> _navigateToForm() async {
    await Get.to(
      () => LeaveApplyScreen(user: widget.user, business: widget.business),
    );
    _loadApplications();
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF5F5F61),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFF323235),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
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
        title: 'Leave Apply',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        extraActions: [
          IconButton(
            onPressed: _loadApplications,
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
                  hintText: 'Search by leave code, purpose or status...',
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
              child: Text(
                '${_filteredApplications.length}/${_applications.length} Applications',
                style: const TextStyle(
                  color: subtitleColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: primaryColor),
                    )
                  : _filteredApplications.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.event_busy_outlined,
                            size: 64,
                            color: Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _applications.isEmpty
                                ? 'No leave applications found'
                                : 'No matching applications',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_applications.isEmpty) ...[
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _navigateToForm,
                              icon: const Icon(Icons.add),
                              label: const Text('Apply for Leave'),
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
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      itemCount: _filteredApplications.length,
                      itemBuilder: (context, index) {
                        final app = _filteredApplications[index];
                        final leaveCode = app['xcodeleave']?.toString() ?? '-';
                        final fromDate = app['xdatefromreq']?.toString() ?? '-';
                        final toDate = app['xdatetoreq']?.toString() ?? '-';
                        final days = app['xdaysreq']?.toString() ?? '-';
                        final purpose = app['xpurpose']?.toString() ?? '';
                        final status = app['xstatusleave']?.toString() ?? '';
                        final applyDate = app['xdateapply']?.toString() ?? '-';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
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
                                        leaveCode,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                          color: titleColor,
                                        ),
                                      ),
                                    ),
                                    if (status.isNotEmpty)
                                      StatusBadge(
                                        status: status,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                _buildInfoRow('From:', fromDate),
                                const SizedBox(height: 4),
                                _buildInfoRow('To:', toDate),
                                const SizedBox(height: 4),
                                _buildInfoRow('Days:', days),
                                const SizedBox(height: 4),
                                _buildInfoRow('Applied:', applyDate),
                                if (purpose.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    purpose,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: subtitleColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ],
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
        onPressed: _navigateToForm,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
