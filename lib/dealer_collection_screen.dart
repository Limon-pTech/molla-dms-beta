import 'package:flutter/material.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';

import '../utils/snackbar_helper.dart';
import '../utils/modal_sheet_helper.dart';
import 'theme/app_colors.dart';

class DealerCollectionScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const DealerCollectionScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<DealerCollectionScreen> createState() => _DealerCollectionScreenState();
}

class _DealerCollectionScreenState extends State<DealerCollectionScreen> {
  // Data lists
  List<Map<String, dynamic>> _allCustomers = [];
  List<Map<String, dynamic>> _filteredCustomers = [];
  List<Map<String, dynamic>> _allBanks = [];
  List<Map<String, dynamic>> _filteredBanks = [];

  // Selections
  int _selectedZid = AppConfig.zidMollaSalt; // default Salt
  Map<String, dynamic>? _selectedCustomer;
  DateTime _selectedDate = DateTime.now();
  String _paymentMode = 'Cash'; // Cash or Bank
  Map<String, dynamic>? _selectedBank;

  // Controllers
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();

  // State flags
  bool _isLoading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final customers = await DbHelper.getCollectionCustomers();
    final banks = await DbHelper.getCollectionBanks();
    setState(() {
      _allCustomers = customers;
      _allBanks = banks;
      _applyBusinessFilter();
      _isLoading = false;
    });
  }

  void _applyBusinessFilter() {
    _filteredCustomers = _allCustomers.where((c) {
      final zid = c['zid'];
      if (zid == null) return true;
      return zid == _selectedZid;
    }).toList();

    _filteredBanks = _allBanks.where((b) {
      final zid = b['zid'];
      if (zid == null) return true;
      return zid == _selectedZid;
    }).toList();

    // Reset dependent selections when business changes
    _selectedCustomer = null;
    _selectedBank = null;
  }

  void _onBusinessChanged(int zid) {
    setState(() {
      _selectedZid = zid;
      _applyBusinessFilter();
    });
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _pickCustomerWithSearch() async {
    final selected =
        await ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
          context: context,
          title: 'Select Customer',
          items: _filteredCustomers,
          hintText: 'Search by ID, Name',
          safeArea: true,
          searchMatcher: (customer, query) {
            final name = (customer['name'] ?? '').toString().toLowerCase();
            final code = (customer['xcus'] ?? '').toString().toLowerCase();
            return name.contains(query) || code.contains(query);
          },
          itemBuilder: (context, customer) {
            final customerId = (customer['id'] ?? customer['xcus'] ?? '-')
                .toString();
            final customerName = (customer['name'] ?? '').toString();
            return Material(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                title: Row(
                  children: [
                    Text(
                      customerId,
                      style: const TextStyle(
                        color: Color(0xFF00649A),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      customerName.isEmpty ? 'Unnamed customer' : customerName,
                      style: const TextStyle(
                        color: Color(0xFF5F5F61),
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF545F73),
                ),
                onTap: () => Navigator.pop(context, customer),
              ),
            );
          },
        );

    if (selected != null && mounted) {
      setState(() => _selectedCustomer = selected);
    }
  }

  void _showBankSelectionBottomSheet() {
    ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
      context: context,
      title: 'Select Bank Account',
      items: _filteredBanks,
      hintText: 'Search bank name or account...',
      searchMatcher: (bank, query) {
        final name = (bank['xbank'] ?? '').toString().toLowerCase();
        final acc = (bank['xbankacc'] ?? '').toString().toLowerCase();
        return name.contains(query) || acc.contains(query);
      },
      itemBuilder: (context, bank) {
        return ListTile(
          leading: const Icon(Icons.account_balance, color: Color(0xFF6366F1)),
          title: Text(
            bank['xbank'] ?? 'Unnamed',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(bank['xbankacc'] ?? ''),
          onTap: () {
            setState(() {
              _selectedBank = bank;
            });
            Navigator.pop(context);
          },
        );
      },
    );
  }

  Future<void> _submitCollection() async {
    if (_selectedCustomer == null) {
      SnackBarHelper.showWarning('Please select a customer.');
      return;
    }

    final enteredAmount = double.tryParse(_amountController.text) ?? 0.0;
    if (enteredAmount <= 0) {
      SnackBarHelper.showWarning('Please enter a valid collection amount.');
      return;
    }

    if (_paymentMode == 'Bank' && _selectedBank == null) {
      SnackBarHelper.showWarning('Please select a bank account.');
      return;
    }

    setState(() => _submitting = true);

    final payload = {
      'xdate': _selectedDate.toIso8601String().split('T')[0],
      'xtype': _paymentMode,
      'xcus': _selectedCustomer!['xcus'],
      'xbank': _paymentMode == 'Bank' ? (_selectedBank!['xbankacc'] ?? '') : '',
      'xpayact': _paymentMode == 'Cash'
          ? '210900'
          : (_selectedBank?['xpayact'] ?? '114200'),
      'xprime': enteredAmount,
      'xinfo': _remarksController.text,
      'xemail': widget.user['email'] ?? 'support@progenytech.com',
      'zid': _selectedZid,
      'xrecfrom': 'Mobile App',
      'xstatus': 'Submitted',
      'xcur': 'BDT',
      'xexch': 1.0,
      'xdatecon': _selectedDate.toIso8601String().split('T')[0],
      'xdateapp': '2999-12-31',
    };

    final success = await DbHelper.submitDealerCollection(payload);

    setState(() => _submitting = false);

    if (success && mounted) {
      _showSuccessDialog(enteredAmount);
    } else if (mounted) {
      SnackBarHelper.showError(
        'Failed to submit collection. Please try again.',
      );
    }
  }

  void _showSuccessDialog(double amount) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              SizedBox(width: 10),
              Text(
                'Collection Saved',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Collection of BDT ${amount.toStringAsFixed(2)} has been submitted successfully.',
                style: const TextStyle(fontSize: 15),
              ),
              const SizedBox(height: 12),
              Text(
                'Customer: ${_selectedCustomer?['name']}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Text(
                'Business: ${_selectedZid == AppConfig.zidMollaSalt ? 'Salt' : 'Agro'}',
                style: const TextStyle(fontSize: 13),
              ),
              Text(
                'Payment Mode: $_paymentMode',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text(
                'Back to Home',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF6366F1),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _resetForm();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF545F73),
                foregroundColor: Colors.white,
              ),
              child: const Text('New Entry'),
            ),
          ],
        );
      },
    );
  }

  void _resetForm() {
    setState(() {
      _selectedCustomer = null;
      _selectedBank = null;
      _amountController.clear();
      _remarksController.clear();
      _selectedDate = DateTime.now();
      _paymentMode = 'Cash';
    });
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    final selectedBusinessLabel = _selectedZid == AppConfig.zidMollaSalt
        ? 'Salt'
        : 'Agro';

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Dealer Collection',
                elevation: 0.5,
        leadingIconColor: primaryColor,
        titleStyle: const TextStyle(
          color: titleColor,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card: Collection Details
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'COLLECTION DETAILS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    letterSpacing: 1.2,
                                    fontWeight: FontWeight.w800,
                                    color: subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Business Selection
                                Row(
                                  children: [
                                    Expanded(
                                      child: ChoiceChip(
                                        label: const Center(
                                          child: Text(
                                            'Salt',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        selected:
                                            _selectedZid ==
                                            AppConfig.zidMollaSalt,
                                        onSelected: (selected) {
                                          if (selected) {
                                            _onBusinessChanged(
                                              AppConfig.zidMollaSalt,
                                            );
                                          }
                                        },
                                        selectedColor: const Color(
                                          0xFF00649A,
                                        ).withValues(alpha: 0.15),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedZid ==
                                                  AppConfig.zidMollaSalt
                                              ? const Color(0xFF00649A)
                                              : subtitleColor,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ChoiceChip(
                                        label: const Center(
                                          child: Text(
                                            'Agro',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        selected:
                                            _selectedZid ==
                                            AppConfig.zidMollaAgro,
                                        onSelected: (selected) {
                                          if (selected) {
                                            _onBusinessChanged(
                                              AppConfig.zidMollaAgro,
                                            );
                                          }
                                        },
                                        selectedColor: const Color(
                                          0xFF4CAF50,
                                        ).withValues(alpha: 0.15),
                                        labelStyle: TextStyle(
                                          color:
                                              _selectedZid ==
                                                  AppConfig.zidMollaAgro
                                              ? const Color(0xFF4CAF50)
                                              : subtitleColor,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // Selected Business Indicator
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        _selectedZid == AppConfig.zidMollaSalt
                                        ? const Color(
                                            0xFF00649A,
                                          ).withValues(alpha: 0.08)
                                        : const Color(
                                            0xFF4CAF50,
                                          ).withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.business_outlined,
                                        size: 18,
                                        color:
                                            _selectedZid ==
                                                AppConfig.zidMollaSalt
                                            ? const Color(0xFF00649A)
                                            : const Color(0xFF4CAF50),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Selected Business: $selectedBusinessLabel',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color:
                                              _selectedZid ==
                                                  AppConfig.zidMollaSalt
                                              ? const Color(0xFF00649A)
                                              : const Color(0xFF4CAF50),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Customer Selection Trigger
                                InkWell(
                                  onTap: _pickCustomerWithSearch,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Colors.grey.shade300,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.person_outline,
                                          color: primaryColor,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            _selectedCustomer != null
                                                ? '${_selectedCustomer!['name']} (${_selectedCustomer!['xcus']})'
                                                : 'Choose Customer...',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight:
                                                  _selectedCustomer != null
                                                  ? FontWeight.bold
                                                  : FontWeight.normal,
                                              color: _selectedCustomer != null
                                                  ? titleColor
                                                  : subtitleColor,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.arrow_drop_down,
                                          color: primaryColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Date Picker Trigger
                                InkWell(
                                  onTap: _selectDate,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Colors.grey.shade300,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.calendar_month_outlined,
                                          color: primaryColor,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            'Date: ${_selectedDate.toIso8601String().split('T')[0]}',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              color: titleColor,
                                            ),
                                          ),
                                        ),
                                        const Icon(
                                          Icons.edit_outlined,
                                          color: primaryColor,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Payment Mode Selection
                                Row(
                                  children: [
                                    Expanded(
                                      child: ChoiceChip(
                                        label: const Center(
                                          child: Text(
                                            'Cash',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        selected: _paymentMode == 'Cash',
                                        onSelected: (selected) {
                                          if (selected) {
                                            setState(() {
                                              _paymentMode = 'Cash';
                                              _selectedBank = null;
                                            });
                                          }
                                        },
                                        selectedColor: primaryColor.withValues(
                                          alpha: 0.15,
                                        ),
                                        labelStyle: TextStyle(
                                          color: _paymentMode == 'Cash'
                                              ? primaryColor
                                              : subtitleColor,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ChoiceChip(
                                        label: const Center(
                                          child: Text(
                                            'Bank',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        selected: _paymentMode == 'Bank',
                                        onSelected: (selected) {
                                          if (selected) {
                                            setState(() {
                                              _paymentMode = 'Bank';
                                            });
                                          }
                                        },
                                        selectedColor: primaryColor.withValues(
                                          alpha: 0.15,
                                        ),
                                        labelStyle: TextStyle(
                                          color: _paymentMode == 'Bank'
                                              ? primaryColor
                                              : subtitleColor,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_paymentMode == 'Bank') ...[
                                  const SizedBox(height: 16),
                                  // Bank Account Searchable Selector
                                  InkWell(
                                    onTap: _showBankSelectionBottomSheet,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: Colors.grey.shade300,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.account_balance_outlined,
                                            color: primaryColor,
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              _selectedBank != null
                                                  ? '${_selectedBank!['xbank'] ?? ''} - ${_selectedBank!['xbankacc'] ?? ''}'
                                                  : 'Select Bank Account...',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight:
                                                    _selectedBank != null
                                                    ? FontWeight.bold
                                                    : FontWeight.normal,
                                                color: _selectedBank != null
                                                    ? titleColor
                                                    : subtitleColor,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const Icon(
                                            Icons.arrow_drop_down,
                                            color: primaryColor,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),

                                // Collection Amount input
                                TextField(
                                  controller: _amountController,
                                  keyboardType: TextInputType.number,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6366F1),
                                  ),
                                  decoration: InputDecoration(
                                    labelText: 'Collection Amount (BDT)',
                                    labelStyle: const TextStyle(
                                      fontSize: 14,
                                      color: subtitleColor,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.payments,
                                      color: Color(0xFF6366F1),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Remarks
                                TextField(
                                  controller: _remarksController,
                                  maxLines: 2,
                                  decoration: InputDecoration(
                                    labelText: 'Remarks / Collection Info',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                // Bottom Submit Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        offset: const Offset(0, -3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _submitCollection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: _submitting
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Submit Collection',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
