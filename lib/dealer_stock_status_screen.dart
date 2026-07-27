import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import 'config/app_config.dart';
import '../widgets/common_app_bar.dart';

import '../utils/snackbar_helper.dart';
import '../utils/modal_sheet_helper.dart';
import 'theme/app_colors.dart';

class DealerStockStatusScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;

  const DealerStockStatusScreen({
    super.key,
    required this.user,
    required this.business,
  });

  @override
  State<DealerStockStatusScreen> createState() =>
      _DealerStockStatusScreenState();
}

class _DealerStockStatusScreenState extends State<DealerStockStatusScreen> {
  int _selectedZid = AppConfig.zidMollaSalt;
  List<Map<String, dynamic>> _dealers = [];
  Map<String, dynamic>? _selectedDealer;
  final TextEditingController _fromItemController = TextEditingController(
    text: '0',
  );
  final TextEditingController _toItemController = TextEditingController(
    text: 'zzzz',
  );

  List<Map<String, dynamic>> _stockItems = [];
  bool _isLoadingDealers = true;
  bool _isLoadingStock = false;

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadDealers();
  }

  Future<void> _loadDealers() async {
    setState(() => _isLoadingDealers = true);
    final dealers = await DbHelper.getDealers(_selectedZid);
    setState(() {
      _dealers = dealers;
      _selectedDealer = null;
      _isLoadingDealers = false;
    });
  }

  void _onBusinessChanged(int zid) {
    setState(() {
      _selectedZid = zid;
    });
    _loadDealers();
  }

  void _showDealerSelectionBottomSheet() {
    ModalSheetHelper.showSearchPicker<Map<String, dynamic>>(
      context: context,
      title: 'Select Dealer',
      items: _dealers,
      hintText: 'Search dealer code or name...',
      searchMatcher: (dealer, query) {
        final name = (dealer['name'] ?? '').toString().toLowerCase();
        final code = (dealer['xcus'] ?? '').toString().toLowerCase();
        return name.contains(query) || code.contains(query);
      },
      itemBuilder: (context, dealer) {
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFF00649A).withValues(alpha: 0.1),
            child: Text(
              (dealer['name'] ?? '?').toString().toUpperCase()[0],
              style: const TextStyle(
                color: Color(0xFF00649A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          title: Text(
            dealer['xcus']?.toString() ?? '-',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(dealer['name']?.toString() ?? 'Unnamed'),
          onTap: () {
            setState(() {
              _selectedDealer = dealer;
            });
            Navigator.pop(context);
          },
        );
      },
    );
  }

  Future<void> _fetchStock() async {
    if (_selectedDealer == null) {
      SnackBarHelper.showWarning('Please select a dealer');
      return;
    }

    final fromItem = _fromItemController.text.trim();
    final toItem = _toItemController.text.trim();

    if (fromItem.isEmpty || toItem.isEmpty) {
      SnackBarHelper.showWarning('Please enter both From and To item codes');
      return;
    }

    setState(() => _isLoadingStock = true);
    final stockItems = await DbHelper.getDealerStockStatus(
      _selectedZid,
      _selectedDealer!['xcus'].toString(),
      fromItem,
      toItem,
    );
    setState(() {
      _stockItems = stockItems;
      _isLoadingStock = false;
    });
  }

  String _formatStock(dynamic qty) {
    final number = qty is num
        ? qty.toDouble()
        : double.tryParse(qty.toString()) ?? 0.0;
    return number.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _fromItemController.dispose();
    _toItemController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);
    const subtitleColor = Color(0xFF5F5F61);

    final selectedBusinessLabel = _selectedZid == AppConfig.zidMollaSalt
        ? 'Salt'
        : 'Agro';

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Dealer Stock Status',
                elevation: 0.5,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        titleStyle: const TextStyle(
          color: titleColor,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
      body: _isLoadingDealers
          ? const Center(child: CircularProgressIndicator(color: primaryColor))
          : SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Business Selection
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
                                    'BUSINESS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.w800,
                                      color: subtitleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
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
                                  const SizedBox(height: 12),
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
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Filters Card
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
                                    'FILTERS',
                                    style: TextStyle(
                                      fontSize: 11,
                                      letterSpacing: 1.2,
                                      fontWeight: FontWeight.w800,
                                      color: subtitleColor,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  // Dealer Selection
                                  InkWell(
                                    onTap: _showDealerSelectionBottomSheet,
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
                                              _selectedDealer != null
                                                  ? '${_selectedDealer!['name']} (${_selectedDealer!['xcus']})'
                                                  : 'Choose Dealer...',
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight:
                                                    _selectedDealer != null
                                                    ? FontWeight.bold
                                                    : FontWeight.normal,
                                                color: _selectedDealer != null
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
                                  const SizedBox(height: 25),
                                  // Item Range
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _fromItemController,
                                          decoration: InputDecoration(
                                            labelText: 'From Item',
                                            prefixIcon: const Icon(
                                              Icons.format_list_numbered,
                                              color: primaryColor,
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  vertical: 14,
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: TextField(
                                          controller: _toItemController,
                                          decoration: InputDecoration(
                                            labelText: 'To Item',
                                            prefixIcon: const Icon(
                                              Icons.format_list_numbered,
                                              color: primaryColor,
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  vertical: 14,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: _isLoadingStock ? null : _fetchStock,
                              icon: _isLoadingStock
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.search),
                              label: const Text(
                                'Show Stock',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryDark,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),
                          // Results Header
                          if (_stockItems.isNotEmpty) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'STOCK RESULTS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    letterSpacing: 1.2,
                                    fontWeight: FontWeight.w800,
                                    color: subtitleColor,
                                  ),
                                ),
                                Text(
                                  '${_stockItems.length} items',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: subtitleColor,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          // Results List
                           ...List.generate(_stockItems.length, (index) {
                             final item = _stockItems[index];
                             final xitem = item['xitem']?.toString() ?? '';
                             final xdesc = item['xdesc']?.toString() ?? '';
                             final xqtyavail = _formatStock(item['xqtyavail']);
                             final xunitalt = (item['xunitalt'] ?? '').toString();
                             final convQty = _formatStock(item['conv_qty']);
                             final xunitstk = (item['xunitstk'] ?? '').toString();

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
                                         Container(
                                           padding: const EdgeInsets.symmetric(
                                             horizontal: 8,
                                             vertical: 4,
                                           ),
                                           decoration: BoxDecoration(
                                             color: const Color(
                                               0xFF00649A,
                                             ).withValues(alpha: 0.1),
                                             borderRadius: BorderRadius.circular(
                                               6,
                                             ),
                                           ),
                                           child: Text(
                                             xitem,
                                             style: const TextStyle(
                                               color: Color(0xFF00649A),
                                               fontWeight: FontWeight.w800,
                                               fontSize: 13,
                                             ),
                                           ),
                                         ),
                                         const Spacer(),
                                         Column(
                                           crossAxisAlignment: CrossAxisAlignment.end,
                                           children: [
                                             Row(
                                               children: [
                                                 Text(
                                                   xqtyavail,
                                                   style: const TextStyle(
                                                     fontSize: 18,
                                                     fontWeight: FontWeight.w900,
                                                     color: Color(0xFF2A78B0),
                                                   ),
                                                 ),
                                                 if (xunitalt.isNotEmpty) ...[
                                                   const SizedBox(width: 6),
                                                   Text(
                                                     xunitalt,
                                                     style: const TextStyle(
                                                       fontSize: 13,
                                                       fontWeight: FontWeight.w700,
                                                       color: subtitleColor,
                                                     ),
                                                   ),
                                                 ],
                                               ],
                                             ),
                                             if (xunitstk.isNotEmpty) ...[
                                               const SizedBox(height: 2),
                                               Row(
                                                 children: [
                                                   Text(
                                                     convQty,
                                                     style: const TextStyle(
                                                       fontSize: 13,
                                                       fontWeight: FontWeight.w700,
                                                       color: Color(0xFF545F73),
                                                     ),
                                                   ),
                                                   const SizedBox(width: 6),
                                                   Text(
                                                     xunitstk,
                                                     style: const TextStyle(
                                                       fontSize: 13,
                                                       fontWeight: FontWeight.w700,
                                                       color: subtitleColor,
                                                     ),
                                                   ),
                                                 ],
                                               ),
                                             ],
                                           ],
                                         ),
                                       ],
                                     ),
                                     const SizedBox(height: 8),
                                     Text(
                                       xdesc.isEmpty ? 'No description' : xdesc,
                                       style: const TextStyle(
                                         fontSize: 14,
                                         fontWeight: FontWeight.w600,
                                         color: titleColor,
                                       ),
                                     ),
                                     const SizedBox(height: 4),
                                     const Text(
                                       'Available Stock',
                                       style: TextStyle(
                                         fontSize: 11,
                                         fontWeight: FontWeight.w600,
                                         color: subtitleColor,
                                       ),
                                     ),
                                   ],
                                 ),
                               ),
                             );
                           }),
                          if (!_isLoadingStock &&
                              _stockItems.isEmpty &&
                              _selectedDealer != null) ...[
                            const SizedBox(height: 40),
                            const Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.inventory_2_outlined,
                                    size: 64,
                                    color: Color(0xFFD1D5DB),
                                  ),
                                  SizedBox(height: 16),
                                  Text(
                                    'No stock found for the selected criteria',
                                    style: TextStyle(
                                      color: subtitleColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
