import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';
import 'leave_recommend_detail_screen.dart';
import 'leave_sanction_detail_screen.dart';

enum LeaveApprovalType { recommend, sanction }

class LeaveApprovalListScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final LeaveApprovalType type;

  const LeaveApprovalListScreen({
    super.key,
    required this.user,
    required this.business,
    required this.type,
  });

  @override
  State<LeaveApprovalListScreen> createState() =>
      _LeaveApprovalListScreenState();
}

class _LeaveApprovalListScreenState extends State<LeaveApprovalListScreen> {
  List<Map<String, dynamic>> _applications = [];
  List<Map<String, dynamic>> _filteredApplications = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  int get _businessId {
    final id = widget.business['id'];
    if (id is int) return id;
    return int.tryParse(id?.toString() ?? '') ?? AppConfig.zidMollaSalt;
  }

  String get _email => widget.user['email']?.toString() ?? '';

  bool get _isRecommend => widget.type == LeaveApprovalType.recommend;

  String get _title => _isRecommend ? 'Leave Recommend' : 'Leave Sanction';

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

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  Future<void> _loadApplications() async {
    setState(() => _isLoading = true);
    final applications = _isRecommend
        ? await DbHelper.getLeaveRecommendList(
            businessId: _businessId,
            email: _email,
          )
        : await DbHelper.getLeaveSanctionList(
            businessId: _businessId,
            email: _email,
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
        final emp = (a['xempnum'] ?? '').toString().toLowerCase();
        final name = (a['employee_name'] ?? '').toString().toLowerCase();
        final purpose = (a['xpurpose'] ?? '').toString().toLowerCase();
        return code.contains(query) ||
            emp.contains(query) ||
            name.contains(query) ||
            purpose.contains(query);
      }).toList();
    });
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() => _filteredApplications = _applications);
  }

  void _openDetail(Map<String, dynamic> app) {
    if (_isRecommend) {
      Get.to(
        () => LeaveRecommendDetailScreen(
          user: widget.user,
          business: widget.business,
          application: app,
        ),
      );
    } else {
      Get.to(
        () => LeaveSanctionDetailScreen(
          user: widget.user,
          business: widget.business,
          application: app,
        ),
      );
    }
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
        title: _title,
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
                  hintText: 'Search employee, leave code or purpose...',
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
                '${_filteredApplications.length}/${_applications.length} Pending',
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
                          Icon(
                            _isRecommend
                                ? Icons.rate_review_outlined
                                : Icons.verified_outlined,
                            size: 64,
                            color: const Color(0xFFD1D5DB),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _applications.isEmpty
                                ? 'No pending applications'
                                : 'No matching applications',
                            style: const TextStyle(
                              color: subtitleColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      itemCount: _filteredApplications.length,
                      itemBuilder: (context, index) {
                        final app = _filteredApplications[index];
                        final employeeName =
                            app['employee_name']?.toString() ?? '';
                        final empNum = app['xempnum']?.toString() ?? '-';
                        final displayName = employeeName.isNotEmpty
                            ? '$employeeName ($empNum)'
                            : empNum;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: InkWell(
                            onTap: () => _openDetail(app),
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    app['xcodeleave']?.toString() ?? '-',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                      color: titleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildInfoRow('Employee:', displayName),
                                  const SizedBox(height: 4),
                                  _buildInfoRow(
                                    'From:',
                                    app['xdatefromreq']?.toString() ?? '-',
                                  ),
                                  const SizedBox(height: 4),
                                  _buildInfoRow(
                                    'To:',
                                    app['xdatetoreq']?.toString() ?? '-',
                                  ),
                                  const SizedBox(height: 4),
                                  _buildInfoRow(
                                    'Days:',
                                    app['xdaysreq']?.toString() ?? '-',
                                  ),
                                  if ((app['xrecommendedby']?.toString() ?? '')
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    _buildInfoRow(
                                      'Recommended by:',
                                      app['xrecommendedby']?.toString() ?? '',
                                    ),
                                  ],
                                  if ((app['xpurpose']?.toString() ?? '')
                                      .isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      app['xpurpose'].toString(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: subtitleColor,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Color(0xFF545F73),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Tap to review',
                                        style: TextStyle(
                                          color: const Color(0xFF545F73),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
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
      ),
    );
  }
}
