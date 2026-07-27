import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/gps_location_map_widget.dart';

import '../utils/snackbar_helper.dart';
import '../utils/modal_sheet_helper.dart';
import '../theme/app_colors.dart';

class AddCustomerScreen extends StatefulWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final Map<String, dynamic>? existingCustomer;

  const AddCustomerScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    this.existingCustomer,
  });

  @override
  State<AddCustomerScreen> createState() => _AddCustomerScreenState();
}

class _AddCustomerScreenState extends State<AddCustomerScreen> {
  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: widget.user, business: widget.business),
    );
  }

  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _radController = TextEditingController();
  List<String> _customerGroups = [];
  String? _selectedGroup;

  String _wholesaler = 'No';
  List<Map<String, dynamic>> _dealers = [];
  String? _selectedDealerXcus;
  String? _selectedDealerName;

  double? _latitude;
  double? _longitude;
  bool _isFetchingLocation = false;
  String _locationStatus = 'No location selected.';
  bool _isSaving = false;

  bool get _isEditing => widget.existingCustomer != null;
  int? get _customerXrow {
    final raw = widget.existingCustomer?['id'];
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '');
  }

  String get _screenTitle => _isEditing ? 'Edit Customer' : 'Add New Customer';

  @override
  void initState() {
    super.initState();
    _loadCustomerGroups();
    _loadDealers();
    if (_isEditing) {
      _loadExistingData();
    } else {
      _fetchLocation();
    }
  }

  void _loadExistingData() {
    final c = widget.existingCustomer!;
    _nameController.text = (c['name'] ?? '').toString();
    _phoneController.text = (c['phone'] ?? '').toString();
    _addressController.text = (c['address'] ?? '').toString();
    _radController.text = (c['rad'] ?? '').toString();
    _selectedGroup = (c['gcus'] ?? '').toString();
    _wholesaler = (c['xdealertype'] ?? 'Retail').toString();
    _selectedDealerXcus = (c['xdealer'] ?? '').toString();
    _selectedDealerName = (c['xdealer'] ?? '').toString();
    final lat = double.tryParse((c['lat'] ?? '').toString());
    final lon = double.tryParse((c['lon'] ?? '').toString());
    if (lat != null && lon != null) {
      setState(() {
        _latitude = lat;
        _longitude = lon;
        _locationStatus = 'Location acquired successfully.';
      });
    }
  }

  Future<void> _loadDealers() async {
    final dealers = await DbHelper.getDealers(widget.businessId);
    if (!mounted) return;
    setState(() {
      _dealers = dealers;
    });
  }

  Future<void> _loadCustomerGroups() async {
    final groups = await DbHelper.getCustomerGroupCodes();
    if (!mounted) return;
    setState(() {
      _customerGroups = groups;
      if (_selectedGroup != null && !groups.contains(_selectedGroup)) {
        _selectedGroup = null;
      }
      if (_selectedGroup == null && groups.isNotEmpty) {
        _selectedGroup = groups.first;
      }
    });
  }

  Future<void> _fetchLocation() async {
    setState(() {
      _isFetchingLocation = true;
      _locationStatus = 'Fetching location...';
    });

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationStatus = 'Location services are disabled.';
          _isFetchingLocation = false;
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _locationStatus = 'Location permissions are denied.';
            _isFetchingLocation = false;
          });
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _locationStatus = 'Location permissions are permanently denied.';
          _isFetchingLocation = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (mounted) {
        setState(() {
          _latitude = position.latitude;
          _longitude = position.longitude;
          _locationStatus = 'Location acquired successfully.';
          _isFetchingLocation = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _locationStatus = 'Failed to fetch location.';
          _isFetchingLocation = false;
        });
      }
    }
  }

  Future<void> _saveDraft() async {
    await _submit(status: 'Draft');
  }

  Future<void> _requestApproval() async {
    await _submit(status: 'Requested');
  }

  Future<void> _submit({required String status}) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_latitude == null || _longitude == null) {
      SnackBarHelper.showError('Please fetch current location first.');
      return;
    }

    setState(() => _isSaving = true);

    bool success;
    if (_isEditing && _customerXrow != null) {
      success = await DbHelper.updateCustomer(
        widget.businessId,
        _customerXrow!,
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        lat: _latitude.toString(),
        lon: _longitude.toString(),
        rad: _radController.text.trim(),
        group: _selectedGroup?.trim() ?? '',
        status: status,
        email: widget.user['email']?.toString(),
        xdealertype: _selectedGroup == 'Retail'
            ? (_wholesaler == 'Yes' ? 'Wholesale' : 'Retail')
            : 'Retail',
        xdealer: _selectedGroup == 'Retail' ? _selectedDealerXcus : null,
      );
    } else {
      success = await DbHelper.addCustomer(
        widget.businessId,
        _nameController.text.trim(),
        _phoneController.text.trim(),
        _addressController.text.trim(),
        _latitude.toString(),
        _longitude.toString(),
        _radController.text.trim(),
        _selectedGroup?.trim() ?? '',
        status: status,
        email: widget.user['email']?.toString(),
        xdealertype: _selectedGroup == 'Retail'
            ? (_wholesaler == 'Yes' ? 'Wholesale' : 'Retail')
            : 'Retail',
        xdealer: _selectedGroup == 'Retail' ? _selectedDealerXcus : null,
      );
    }

    setState(() => _isSaving = false);

    if (success) {
      if (!mounted) return;
      final message = status == 'Draft'
          ? 'Customer saved as draft!'
          : 'Customer submitted for approval!';
      SnackBarHelper.showSuccess(message);
      Navigator.pop(context, true);
    } else {
      if (!mounted) return;
      SnackBarHelper.showError('Failed to save customer.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: CommonAppBar(
        title: _screenTitle,
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: false,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        leadingIconColor: const Color(0xFF1E293B),
        leadingIconSize: 20,
        actionsIconColor: const Color(0xFF64748B),
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Color(0xFF1E293B),
        ),
        extraActions: const [SizedBox(width: 8)],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildLocationSection(theme),
              const SizedBox(height: 24),
              _buildDetailsSection(theme),
              const SizedBox(height: 40),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving ? null : _saveDraft,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 56),
                        side: const BorderSide(color: Color(0xFF6366F1)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Save Draft',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF6366F1),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _requestApproval,
                      child: _isSaving
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _isEditing ? 'Update & Request' : 'Submit Now',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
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
    );
  }

  Widget _buildLocationSection(ThemeData theme) {
    return GpsLocationMapWidget(
      title: 'GPS Location',
      latitude: _latitude,
      longitude: _longitude,
      isFetchingLocation: _isFetchingLocation,
      locationStatus: _locationStatus,
      onUpdatePressed: _fetchLocation,
    );
  }

  Widget _buildDetailsSection(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.person_rounded, color: Color(0xFF6366F1), size: 20),
                SizedBox(width: 8),
                Text(
                  'Customer Details',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildFieldLabel('Customer Name *'),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                hintText: 'Enter business name',
                prefixIcon: Icon(Icons.business_rounded, size: 20),
              ),
              validator: (v) =>
                  v?.trim().isEmpty == true ? 'Name is required' : null,
            ),
            const SizedBox(height: 20),
            _buildFieldLabel('Mobile Number'),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration: const InputDecoration(
                hintText: 'Enter phone number',
                prefixIcon: Icon(Icons.phone_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 20),
            _buildFieldLabel('Address'),
            TextFormField(
              controller: _addressController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Enter full address',
                prefixIcon: Icon(Icons.home_rounded, size: 20),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Group *'),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedGroup,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                        items: _customerGroups
                            .map(
                              (g) => DropdownMenuItem(value: g, child: Text(g)),
                            )
                            .toList(),
                        onChanged: (v) {
                          setState(() {
                            _selectedGroup = v;
                            if (v != 'Retail') {
                              _wholesaler = 'No';
                              _selectedDealerXcus = null;
                              _selectedDealerName = null;
                            }
                          });
                        },
                        validator: (v) => v == null ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel('Radius (m)'),
                      TextFormField(
                        controller: _radController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          hintText: 'Enter Radius',
                          //prefixIcon: Icon(Icons.radar_rounded, size: 20),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_selectedGroup == 'Retail') ...[
              const SizedBox(height: 20),
              _buildFieldLabel('Wholesaler'),
              Row(
                children: [
                  Radio<String>(
                    value: 'No',
                    groupValue: _wholesaler,
                    onChanged: (v) => setState(() => _wholesaler = v!),
                  ),
                  const Text('No'),
                  Radio<String>(
                    value: 'Yes',
                    groupValue: _wholesaler,
                    onChanged: (v) => setState(() => _wholesaler = v!),
                  ),
                  const Text('Yes'),
                ],
              ),
              const SizedBox(height: 20),
              _buildFieldLabel('Dealer Warehouse'),
              Material(
                color: _selectedDealerXcus == null
                    ? const Color(0xFFF6F3F4)
                    : const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: () async {
                    if (_dealers.isEmpty) {
                      await _loadDealers();
                    }
                    if (!mounted) return;
                    final selected =
                        await ModalSheetHelper.showSearchPicker<
                          Map<String, dynamic>
                        >(
                          context: context,
                          title: 'Select Dealer Warehouse',
                          items: _dealers,
                          hintText: 'Search dealer...',
                          searchMatcher: (dealer, query) {
                            final name = (dealer['name'] ?? '')
                                .toString()
                                .toLowerCase();
                            final code = (dealer['xcus'] ?? '')
                                .toString()
                                .toLowerCase();
                            return name.contains(query) || code.contains(query);
                          },
                          itemBuilder: (context, dealer) {
                            final name = (dealer['name'] ?? '').toString();
                            final xcus = (dealer['xcus'] ?? '').toString();
                            return Material(
                              color: const Color(0xFFFFFFFF),
                              borderRadius: BorderRadius.circular(12),
                              child: ListTile(
                                title: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      xcus.isEmpty ? '-' : xcus,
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
                                      name.isEmpty ? 'Unnamed dealer' : name,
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
                                onTap: () => Navigator.pop(context, dealer),
                              ),
                            );
                          },
                        );
                    if (selected != null) {
                      setState(() {
                        _selectedDealerXcus = (selected['xcus'] ?? '')
                            .toString();
                        _selectedDealerName = (selected['name'] ?? '')
                            .toString();
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    child: _selectedDealerXcus == null
                        ? Row(
                            children: [
                              const Icon(
                                Icons.search,
                                color: Color(0xFF6B7280),
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Search dealer name or ID...',
                                  style: TextStyle(
                                    color: const Color(0xFF6B7280),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Text(
                                'SELECT',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF4A7AA4),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                          )
                        : Column(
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
                                      color: const Color(0xFF00649A),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'ID: ${_selectedDealerXcus ?? '-'}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  const Text(
                                    'CHANGE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF4A7AA4),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _selectedDealerName ?? 'Unnamed dealer',
                                style: const TextStyle(
                                  color: Color(0xFF323235),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1E293B),
        ),
      ),
    );
  }
}
