import 'package:flutter/material.dart';
import 'api/api_routes.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';

import '../utils/snackbar_helper.dart';
import '../utils/modal_sheet_helper.dart';

class CollectionScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const CollectionScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  // Lists
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _banks = [];
  List<Map<String, dynamic>> _invoices = [];

  // Selections
  Map<String, dynamic>? _selectedCustomer;
  DateTime _selectedDate = DateTime.now();
  String _paymentMode = 'Cash'; // Cash or Bank
  Map<String, dynamic>? _selectedBank;

  // Controllers
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _chequeController = TextEditingController();
  final TextEditingController _branchController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();

  // State flags
  bool _isLoading = true;
  bool _loadingInvoices = false;
  bool _submitting = false;

  // Collection marking and allocations
  final Set<String> _markedInvoices = {};
  final Map<String, double> _allocations = {};

  @override
  void initState() {
    super.initState();
    _loadData();
    _amountController.addListener(_onAmountChanged);
  }

  @override
  void dispose() {
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    _chequeController.dispose();
    _branchController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final customers = await DbHelper.getCollectionCustomers();
    final banks = await DbHelper.getCollectionBanks();
    setState(() {
      _customers = customers;
      _banks = banks;
      _isLoading = false;
    });
  }

  Future<void> _loadInvoices(String xcus) async {
    setState(() => _loadingInvoices = true);
    final invoices = await DbHelper.getUnpaidInvoices(xcus);
    setState(() {
      _invoices = invoices;
      _markedInvoices.clear();
      _allocations.clear();
      _loadingInvoices = false;
    });
    _onAmountChanged();
  }

  void _onAmountChanged() {
    final enteredAmount = double.tryParse(_amountController.text) ?? 0.0;
    _distributeAmount(enteredAmount);
  }

  void _distributeAmount(double amount) {
    setState(() {
      _allocations.clear();
      double remaining = amount;

      // Automatically allocate to marked invoices first
      for (final invoice in _invoices) {
        final invNum = invoice['xinvnum'].toString();
        if (_markedInvoices.contains(invNum)) {
          final maxPossible = (invoice['unpaid_amount'] as num).toDouble();
          final allocated = remaining >= maxPossible ? maxPossible : remaining;
          _allocations[invNum] = double.parse(allocated.toStringAsFixed(2));
          remaining -= allocated;
        }
      }
    });
  }

  void _toggleInvoiceMark(String invNum) {
    setState(() {
      if (_markedInvoices.contains(invNum)) {
        _markedInvoices.remove(invNum);
      } else {
        _markedInvoices.add(invNum);
      }
    });
    _onAmountChanged();
  }

  double get _totalAllocated {
    return _allocations.values.fold(0.0, (sum, val) => sum + val);
  }

  double get _enteredAmount {
    return double.tryParse(_amountController.text) ?? 0.0;
  }

  void _showCustomerSelectionBottomSheet() {
    ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
      context: context,
      title: 'Select Customer',
      items: _customers,
      hintText: 'Search customer code or name...',
      searchMatcher: (customer, query) {
        final name = (customer['name'] ?? '').toString().toLowerCase();
        final code = (customer['xcus'] ?? '').toString().toLowerCase();
        return name.contains(query) || code.contains(query);
      },
      itemBuilder: (context, customer) {
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFF6366F1).withValues(alpha: 0.1),
            child: Text(
              (customer['name'] ?? '?')[0].toUpperCase(),
              style: const TextStyle(
                color: Color(0xFF6366F1),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            customer['name'] ?? 'Unnamed',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text('Code: ${customer['xcus']}'),
          onTap: () {
            setState(() {
              _selectedCustomer = customer;
            });
            Navigator.pop(context);
            _loadInvoices(customer['xcus']);
          },
        );
      },
    );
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

  Future<void> _submitCollection() async {
    if (_selectedCustomer == null) {
      SnackBarHelper.showWarning('Please select a customer first.');
      return;
    }
    final enteredAmount = _enteredAmount;
    if (enteredAmount <= 0) {
      SnackBarHelper.showWarning('Please enter a collection amount.');
      return;
    }
    if (_paymentMode == 'Bank' && _selectedBank == null) {
      SnackBarHelper.showWarning('Please select a bank account.');
      return;
    }

    final totalAllocated = _totalAllocated;
    if ((totalAllocated - enteredAmount).abs() > 0.01) {
      SnackBarHelper.showError(
        'Allocated amount (BDT ${totalAllocated.toStringAsFixed(2)}) must equal entered collection amount (BDT ${enteredAmount.toStringAsFixed(2)}).',
      );
      return;
    }

    setState(() => _submitting = true);

    // Build collections list grouping by business
    final collections = <Map<String, dynamic>>[];

    // Group 1: Salt
    final saltMarked = _invoices
        .where(
          (inv) =>
              inv['zid'] == AppConfig.zidMollaSalt &&
              _markedInvoices.contains(inv['xinvnum']),
        )
        .map((inv) => inv['xinvnum'].toString())
        .toList();
    final saltAlloc = _invoices
        .where(
          (inv) =>
              inv['zid'] == AppConfig.zidMollaSalt &&
              _markedInvoices.contains(inv['xinvnum']),
        )
        .fold(0.0, (sum, inv) => sum + (_allocations[inv['xinvnum']] ?? 0.0));

    if (saltAlloc > 0) {
      collections.add({
        'zid': AppConfig.zidMollaSalt,
        'amount': saltAlloc,
        'markedInvoices': saltMarked,
      });
    }

    // Group 2: Agro
    final agroMarked = _invoices
        .where(
          (inv) =>
              inv['zid'] == AppConfig.zidMollaAgro &&
              _markedInvoices.contains(inv['xinvnum']),
        )
        .map((inv) => inv['xinvnum'].toString())
        .toList();
    final agroAlloc = _invoices
        .where(
          (inv) =>
              inv['zid'] == AppConfig.zidMollaAgro &&
              _markedInvoices.contains(inv['xinvnum']),
        )
        .fold(0.0, (sum, inv) => sum + (_allocations[inv['xinvnum']] ?? 0.0));

    if (agroAlloc > 0) {
      collections.add({
        'zid': AppConfig.zidMollaAgro,
        'amount': agroAlloc,
        'markedInvoices': agroMarked,
      });
    }

    final payload = {
      'xcus': _selectedCustomer!['xcus'],
      'xdate': _selectedDate.toIso8601String().split('T')[0],
      'xtype': _paymentMode,
      'xbank': _paymentMode == 'Bank' ? _selectedBank!['xbankacc'] : '',
      'xbranch': _paymentMode == 'Bank' ? _branchController.text : '',
      'xcheque': _paymentMode == 'Bank' ? _chequeController.text : '',
      'xinfo': _remarksController.text,
      'xemail': widget.user['email'] ?? 'support@progenytech.com',
      'collections': collections,
    };

    final success = await DbHelper.submitCollection(payload);

    setState(() => _submitting = false);

    if (success && mounted) {
      _showSuccessDialog();
    } else if (mounted) {
      SnackBarHelper.showError(
        'Failed to submit collection. Please try again.',
      );
    }
  }

  void _showSuccessDialog() {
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
                'Collection of BDT ${_enteredAmount.toStringAsFixed(2)} has been submitted successfully.',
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
                'Payment Mode: $_paymentMode',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to dashboard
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
                Navigator.pop(context); // Close dialog
                if (_selectedCustomer != null) {
                  _loadInvoices(_selectedCustomer!['xcus']); // Refresh invoices
                }
                _amountController.clear();
                _chequeController.clear();
                _branchController.clear();
                _remarksController.clear();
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

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const surfaceColor = Color(0xFFFFFFFF);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    final enteredAmount = _enteredAmount;
    final totalAllocated = _totalAllocated;
    final remainingAmount = enteredAmount - totalAllocated;

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Retail Collection',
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
                        // Card 1: Details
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
                                const SizedBox(height: 12),
                                // Customer Selection Trigger
                                InkWell(
                                  onTap: _showCustomerSelectionBottomSheet,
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
                                              fontWeight: FontWeight.bold,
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
                                  // Bank Account Dropdown
                                  DropdownButtonFormField<Map<String, dynamic>>(
                                    initialValue: _selectedBank,
                                    decoration: InputDecoration(
                                      labelText: 'Select Bank Account',
                                      prefixIcon: const Icon(
                                        Icons.account_balance_outlined,
                                        color: primaryColor,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    items: _banks.map((bank) {
                                      final busLabel =
                                          bank['zid'] == AppConfig.zidMollaSalt
                                          ? 'Salt'
                                          : 'Agro';
                                      return DropdownMenuItem(
                                        value: bank,
                                        child: Text(
                                          '[$busLabel] ${bank['xbank']} - ${bank['xbankacc']}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedBank = value;
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _chequeController,
                                          decoration: InputDecoration(
                                            labelText: 'Cheque/Ref No',
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: TextField(
                                          controller: _branchController,
                                          decoration: InputDecoration(
                                            labelText: 'Branch Name',
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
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
                                      Icons.attach_money,
                                      color: Color(0xFF6366F1),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Card 2: Unpaid Invoices
                        if (_selectedCustomer != null) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'UNPAID INVOICES',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: subtitleColor,
                                ),
                              ),
                              Text(
                                '${_invoices.length} Invoices Found',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: primaryColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_loadingInvoices)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: primaryColor,
                                ),
                              ),
                            )
                          else if (_invoices.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: surfaceColor,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Column(
                                children: [
                                  Icon(
                                    Icons.check_circle_outline,
                                    size: 48,
                                    color: Colors.green,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    'No unpaid invoices found for this customer.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _invoices.length,
                              itemBuilder: (context, index) {
                                final invoice = _invoices[index];
                                final invNum = invoice['xinvnum'].toString();
                                final isMarked = _markedInvoices.contains(
                                  invNum,
                                );
                                final isSalt =
                                    invoice['zid'] == AppConfig.zidMollaSalt;
                                final businessColor = isSalt
                                    ? const Color(0xFF00649A)
                                    : const Color(0xFF4CAF50);
                                final businessName = isSalt ? 'Salt' : 'Agro';
                                final allocated = _allocations[invNum] ?? 0.0;

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: isMarked
                                        ? BorderSide(
                                            color: businessColor,
                                            width: 1.5,
                                          )
                                        : BorderSide.none,
                                  ),
                                  child: InkWell(
                                    onTap: () => _toggleInvoiceMark(invNum),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          Checkbox(
                                            value: isMarked,
                                            activeColor: businessColor,
                                            onChanged: (_) =>
                                                _toggleInvoiceMark(invNum),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Text(
                                                      invNum,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 15,
                                                        color: titleColor,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: businessColor
                                                            .withValues(
                                                              alpha: 0.1,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        businessName,
                                                        style: TextStyle(
                                                          color: businessColor,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Date: ${invoice['xdate']}',
                                                  style: const TextStyle(
                                                    color: subtitleColor,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Invoice Amt: BDT ${(invoice['invoice_amount'] as num).toDouble().toStringAsFixed(2)}',
                                                  style: const TextStyle(
                                                    color: subtitleColor,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              const Text(
                                                'Unpaid Bal',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: subtitleColor,
                                                ),
                                              ),
                                              Text(
                                                'BDT ${(invoice['unpaid_amount'] as num).toDouble().toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                  color: titleColor,
                                                ),
                                              ),
                                              if (isMarked) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  'Allocated: BDT ${allocated.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    color: businessColor,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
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
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
                // Bottom Bar showing Allocation summary & submit button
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Allocation Progress',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: subtitleColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'BDT ${totalAllocated.toStringAsFixed(2)} / ${enteredAmount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: (remainingAmount.abs() < 0.01)
                                        ? Colors.green
                                        : const Color(0xFF6366F1),
                                  ),
                                ),
                              ],
                            ),
                            if (remainingAmount.abs() > 0.01)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  remainingAmount > 0
                                      ? 'BDT ${remainingAmount.toStringAsFixed(2)} Left'
                                      : 'Overallocated!',
                                  style: TextStyle(
                                    color: Colors.amber.shade900,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            else
                              const Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                    size: 18,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Balanced',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _submitting ? null : _submitCollection,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryColor,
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
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
