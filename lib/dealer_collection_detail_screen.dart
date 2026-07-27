import 'package:dms/utils/common_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import 'dashboard_screen.dart';
import '../widgets/business_type_badge.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/status_badge.dart';
import 'theme/app_colors.dart';
import 'widgets/info_row.dart';

class DealerCollectionDetailScreen extends StatefulWidget {
  final int zid;
  final String xrecnum;
  final String xcus;
  final String xdate;
  final String xstatus;
  final String xtype;
  final String xprime;
  final String customerName;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const DealerCollectionDetailScreen({
    super.key,
    required this.zid,
    required this.xrecnum,
    required this.xcus,
    required this.xdate,
    required this.xstatus,
    required this.xtype,
    required this.xprime,
    required this.customerName,
    required this.user,
    required this.business,
  });

  @override
  State<DealerCollectionDetailScreen> createState() =>
      _DealerCollectionDetailScreenState();
}

class _DealerCollectionDetailScreenState
    extends State<DealerCollectionDetailScreen> {
  Map<String, dynamic> _record = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() => _isLoading = true);
    final record = await DbHelper.getDealerCollectionDetails(
      widget.zid,
      widget.xrecnum,
    );
    setState(() {
      _record = record ?? {};
      _isLoading = false;
    });
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  String _money(dynamic amount) {
    final number = amount is num
        ? amount.toDouble()
        : double.tryParse(amount.toString()) ?? 0.0;
    return number.toStringAsFixed(2);
  }

  String _displayCustomer() {
    final name = widget.customerName.trim();
    final code = widget.xcus.trim();
    return name.isNotEmpty ? name : code;
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);

    final currency = (_record['xcur'] ?? widget.business['currency'] ?? 'BDT')
        .toString();
    final bank = (_record['xbank'] ?? '').toString();
    final payAct = (_record['xpayact'] ?? '').toString();

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: widget.xrecnum,
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: titleColor,
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: primaryColor),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Info Card
                    Card(
                      color: surfaceColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                BusinessTypeBadge(zid: widget.zid),
                                const SizedBox(width: 6),
                                StatusBadge(status: widget.xstatus),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildInfoRow('Receipt No', widget.xrecnum),
                            const SizedBox(height: 1),
                            _buildInfoRow('Customer', _displayCustomer()),
                            const SizedBox(height: 1),
                            _buildInfoRow(
                              'Date',
                              CommonUtils.formatDate(widget.xdate),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),

                    // Payment Details Card
                    Card(
                      color: surfaceColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInfoRow('Payment Type', widget.xtype),
                            if (widget.xtype.toLowerCase() == 'bank') ...[
                              const SizedBox(height: 1),
                              _buildInfoRow('Bank Account', bank),
                              const SizedBox(height: 1),
                              _buildInfoRow('Payment Act', payAct),
                            ],
                            const SizedBox(height: 1),
                            _buildInfoRow(
                              'Total Amount',
                              '${AppConfig.getCurrencySymbol(currency)} ${_money(widget.xprime)}',
                              valueColor: AppColors.primaryDark,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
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
      spacing: 6,
      valueFontWeight: FontWeight.w600,
      valueColor: valueColor,
    );
  }
}
