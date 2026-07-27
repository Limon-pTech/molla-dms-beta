import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import '../widgets/common_app_bar.dart';
import 'expense_claim_detail_screen.dart';

class ExpenseClaimScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final Map<String, dynamic>? claim;

  const ExpenseClaimScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    this.claim,
  });

  @override
  State<ExpenseClaimScreen> createState() => _ExpenseClaimScreenState();
}

class _ExpenseClaimScreenState extends State<ExpenseClaimScreen> {
  final TextEditingController _descriptionController = TextEditingController();
  String? _selectedCategory;
  List<Map<String, dynamic>> _categories = [];
  bool _isLoadingCategories = true;
  bool _isSubmitting = false;
  int _selectedTabIndex = 0;

  List<Map<String, dynamic>> _details = [];
  bool _isLoadingDetails = true;

  String get _xertrn => widget.claim?['xertrn']?.toString() ?? '';
  bool get _isEditing => widget.claim != null;
  bool get _canViewDetails => _xertrn.isNotEmpty;
  bool get _isApproved => (widget.claim?['xstatus']?.toString() ?? '').toLowerCase() == 'approved';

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
    _loadCategories();
    if (_isEditing) {
      _descriptionController.text = widget.claim?['xdesc']?.toString() ?? '';
      _selectedCategory = widget.claim?['xexpcat']?.toString();
      _loadDetails();
    } else {
      _isLoadingDetails = false;
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final cats = await DbHelper.getExpenseCategories(widget.businessId);
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _isLoadingCategories = false;
      if (_categories.isNotEmpty && _selectedCategory == null) {
        _selectedCategory = _categories.first['code']?.toString();
      }
    });
  }

  Future<void> _loadDetails() async {
    if (!_canViewDetails) return;
    setState(() => _isLoadingDetails = true);
    final details = await DbHelper.getExpenseClaimDetails(
      widget.businessId,
      _xertrn,
    );
    if (!mounted) return;
    setState(() {
      _details = details;
      _isLoadingDetails = false;
    });
  }

  String _getTodayDate() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _submit() async {
    if (_descriptionController.text.trim().isEmpty) {
      _showErrorSnack('Please enter a description');
      return;
    }
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      _showErrorSnack('Please select an expense category');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final email = widget.user['email']?.toString() ?? '';
      final result = await DbHelper.createExpenseClaim({
        'businessId': widget.businessId,
        'xdesc': _descriptionController.text.trim(),
        'xexpcat': _selectedCategory,
        'email': email,
      });

      if (!mounted) return;

      if (result != null) {
        _showSuccessSnack('Expense claim $result created successfully');
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted) Navigator.pop(context, true);
      } else {
        _showErrorSnack('Failed to create expense claim');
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

  Future<void> _addDetail() async {
    if (_isApproved) {
      _showErrorSnack('Cannot add details: claim is approved');
      return;
    }
    final result = await Get.to<bool>(
      () => ExpenseClaimDetailScreen(
        businessId: widget.businessId,
        user: widget.user,
        business: widget.business,
        xertrn: _xertrn,
      ),
    );
    if (result == true && mounted) {
      _loadDetails();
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
          title: _isEditing ? 'View Claim' : 'New Expense Claim',
                    elevation: 0,
          leadingIconColor: _primaryColor,
          showHomeButton: true,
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
              Padding(
                padding: const EdgeInsets.fromLTRB(25, 12, 25, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: const Center(
                            child: Text(
                              'Expense',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        selected: _selectedTabIndex == 0,
                        onSelected: _canViewDetails
                            ? (selected) {
                                if (selected) {
                                  setState(() => _selectedTabIndex = 0);
                                }
                              }
                            : null,
                        selectedColor: _accentColor.withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _selectedTabIndex == 0 ? _accentColor : _subtitleColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(
                            color: Color.fromARGB(255, 230, 230, 230),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: const Center(
                            child: Text(
                              'Details',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        selected: _selectedTabIndex == 1,
                        onSelected: _canViewDetails
                            ? (selected) {
                                if (selected) {
                                  setState(() => _selectedTabIndex = 1);
                                  _loadDetails();
                                }
                              }
                            : null,
                        selectedColor: _accentColor.withValues(alpha: 0.15),
                        labelStyle: TextStyle(
                          color: _selectedTabIndex == 1 ? _accentColor : _subtitleColor,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(
                            color: Color.fromARGB(255, 230, 230, 230),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _selectedTabIndex == 0
                    ? _buildExpenseTab()
                    : _buildDetailsTab(),
              ),
              if (!_isEditing)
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
        floatingActionButton: _selectedTabIndex == 1 && _canViewDetails && !_isApproved
            ? FloatingActionButton(
                onPressed: _addDetail,
                child: const Icon(Icons.add, color: Colors.white),
              )
            : null,
      ),
    );
  }

  Widget _buildExpenseTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(25, 0, 25, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          const Text(
            '1. EXPENSE INFORMATION',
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
                  value: _xertrn.isNotEmpty ? _xertrn : 'Auto-generated',
                  icon: Icons.tag_outlined,
                ),
                const SizedBox(height: 16),
                _buildReadOnlyField(
                  label: 'Date',
                  value: _isEditing ? (widget.claim?['xdate']?.toString() ?? _getTodayDate()) : _getTodayDate(),
                  icon: Icons.calendar_today_outlined,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _descriptionController,
                  enabled: !_isEditing,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    hintText: 'Enter expense description',
                    prefixIcon: const Icon(Icons.description_outlined),
                    filled: true,
                    fillColor: _isEditing ? _surfaceLowColor : _surfaceColor,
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
                _isLoadingCategories
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(color: _primaryColor),
                        ),
                      )
                    : _categories.isEmpty
                        ? Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _surfaceLowColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'No expense categories available',
                              style: TextStyle(color: _subtitleColor),
                            ),
                          )
                        : DropdownButtonFormField<String>(
                            initialValue: _selectedCategory,
                            decoration: InputDecoration(
                              labelText: 'Expense Category',
                              prefixIcon: const Icon(Icons.category_outlined),
                              filled: true,
                              fillColor: _surfaceColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            items: _categories
                                .map(
                                  (cat) => DropdownMenuItem<String>(
                                    value: cat['code']?.toString(),
                                    child: Text(cat['code']?.toString() ?? ''),
                                  ),
                                )
                                .toList(),
                            onChanged: _isEditing
                                ? null
                                : (value) {
                                    setState(() {
                                      _selectedCategory = value;
                                    });
                                  },
                          ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsTab() {
    if (!_canViewDetails) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 80,
                width: 80,
                decoration: BoxDecoration(
                  color: _accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.lock_outlined,
                  color: _accentColor,
                  size: 40,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Details Locked',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _titleColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Save this expense claim first to add details.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: _subtitleColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoadingDetails) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(color: _primaryColor),
        ),
      );
    }

    if (_details.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 80,
                width: 80,
                decoration: BoxDecoration(
                  color: _accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  _isApproved ? Icons.lock_outlined : Icons.list_alt_outlined,
                  color: _accentColor,
                  size: 40,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                _isApproved ? 'Approved' : 'No Details Yet',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _titleColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _isApproved
                    ? 'This claim is approved. No more details can be added.'
                    : 'Tap the + button to add expense details.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: _subtitleColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
      itemCount: _details.length,
      itemBuilder: (context, index) {
        final detail = _details[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    detail['xsubhead']?.toString() ?? '-',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: _titleColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    detail['xamount']?.toString() ?? '-',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _accentColor,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (detail['xrem']?.toString().isNotEmpty == true) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail['xrem']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _subtitleColor,
                    ),
                  ),
                ],
                if (detail['xstr06']?.toString().isNotEmpty == true) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Journey No: ${detail['xstr06']?.toString()}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _primaryColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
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
