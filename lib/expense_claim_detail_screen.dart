import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import '../widgets/common_app_bar.dart';
import 'dashboard_screen.dart';

class ExpenseClaimDetailScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final String xertrn;

  const ExpenseClaimDetailScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    required this.xertrn,
  });

  @override
  State<ExpenseClaimDetailScreen> createState() => _ExpenseClaimDetailScreenState();
}

class _ExpenseClaimDetailScreenState extends State<ExpenseClaimDetailScreen> {
  final TextEditingController _costHeadController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();
  String? _selectedJourneyNo;
  List<Map<String, dynamic>> _journeyTracks = [];
  bool _isLoadingJourneys = true;
  bool _isSubmitting = false;

  static const _backgroundColor = Color(0xFFFCF8F9);
  static const _surfaceColor = Color(0xFFFFFFFF);
  static const _surfaceLowColor = Color(0xFFF6F3F4);
  static const _primaryColor = Color(0xFF545F73);
  static const _titleColor = Color(0xFF323235);
  static const _subtitleColor = Color(0xFF5F5F61);
  static const _accentColor = Color(0xFFE07A5F);

  @override
  void initState() {
    super.initState();
    _loadJourneyTracks();
  }

  Future<void> _loadJourneyTracks() async {
    final tracks = await DbHelper.getJourneyTracksForSelection(businessId: widget.businessId);
    if (!mounted) return;
    setState(() {
      _journeyTracks = tracks;
      _isLoadingJourneys = false;
    });
  }

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  Future<void> _submit() async {
    if (_costHeadController.text.trim().isEmpty) {
      _showErrorSnack('Please enter a cost head');
      return;
    }
    if (_amountController.text.trim().isEmpty) {
      _showErrorSnack('Please enter an amount');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final success = await DbHelper.createExpenseClaimDetail({
        'businessId': widget.businessId,
        'xertrn': widget.xertrn,
        'xsubhead': _costHeadController.text.trim(),
        'xamount': _amountController.text.trim(),
        'xrem': _remarksController.text.trim(),
        'xstr06': _selectedJourneyNo ?? '',
      });

      if (!mounted) return;

      if (success) {
        _showSuccessSnack('Detail added successfully');
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted) Navigator.pop(context, true);
      } else {
        _showErrorSnack('Failed to add detail');
      }
    } catch (e) {
      if (!mounted) return;
      _showErrorSnack('Error: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showSuccessSnack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.green.shade600,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showErrorSnack(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: Scaffold(
        backgroundColor: _backgroundColor,
        appBar: CommonAppBar(
          title: 'Add Detail',
                    elevation: 0,
          leadingIconColor: _primaryColor,
          showHomeButton: true,
          onHomePressed: _goDashboard,
          actionsIconColor: _primaryColor,
          titleStyle: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _titleColor,
          ),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(25, 12, 25, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      const Text(
                        '1. EXPENSE DETAIL INFORMATION',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: _subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _surfaceLowColor),
                        ),
                        child: Column(
                          children: [
                            _buildReadOnlyField(
                              label: 'Expense Number',
                              value: widget.xertrn,
                              icon: Icons.tag_outlined,
                            ),
                            const SizedBox(height: 16),
                            _isLoadingJourneys
                                ? const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(16),
                                      child: CircularProgressIndicator(color: _primaryColor),
                                    ),
                                  )
                                : _journeyTracks.isEmpty
                                    ? Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          color: _surfaceLowColor,
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: const Text(
                                          'No journey tracks available',
                                          style: TextStyle(color: _subtitleColor),
                                        ),
                                      )
                                    : DropdownButtonFormField<String>(
                                        initialValue: _selectedJourneyNo,
                                        decoration: InputDecoration(
                                          labelText: 'Journey No.',
                                          prefixIcon: const Icon(Icons.route_outlined),
                                          filled: true,
                                          fillColor: _surfaceColor,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                        items: _journeyTracks
                                            .map(
                                              (track) => DropdownMenuItem<String>(
                                                value: track['xtrnnum']?.toString(),
                                                child: Text(track['xtrnnum']?.toString() ?? ''),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: _isSubmitting
                                            ? null
                                            : (value) {
                                                setState(() {
                                                  _selectedJourneyNo = value;
                                                });
                                              },
                                      ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _costHeadController,
                              enabled: !_isSubmitting,
                              decoration: InputDecoration(
                                labelText: 'Cost Head',
                                hintText: 'Enter cost head',
                                prefixIcon: const Icon(Icons.account_balance_outlined),
                                filled: true,
                                fillColor: _surfaceColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _amountController,
                              enabled: !_isSubmitting,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(
                                labelText: 'Amount',
                                hintText: 'Enter amount',
                                prefixIcon: const Icon(Icons.currency_exchange_outlined),
                                filled: true,
                                fillColor: _surfaceColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _remarksController,
                              enabled: !_isSubmitting,
                              maxLines: 3,
                              decoration: InputDecoration(
                                labelText: 'Remarks',
                                hintText: 'Enter remarks (optional)',
                                prefixIcon: const Icon(Icons.note_outlined),
                                filled: true,
                                fillColor: _surfaceColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 12,
                  bottom: MediaQuery.of(context).viewPadding.bottom + 12,
                ),
                decoration: const BoxDecoration(
                  color: _surfaceColor,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1A000000),
                      blurRadius: 8,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _accentColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Add',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              letterSpacing: 0.3,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _surfaceLowColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: _primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _subtitleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _titleColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
