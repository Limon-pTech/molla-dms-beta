import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'api/api_routes.dart';
import 'dashboard_screen.dart';
import '../widgets/common_app_bar.dart';

class BusinessSelectionScreen extends StatefulWidget {
  final Map<String, dynamic> user;

  const BusinessSelectionScreen({super.key, required this.user});

  @override
  State<BusinessSelectionScreen> createState() =>
      _BusinessSelectionScreenState();
}

class _BusinessSelectionScreenState extends State<BusinessSelectionScreen> {
  List<Map<String, dynamic>> _businesses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBusinesses();
  }

  Future<void> _loadBusinesses() async {
    setState(() => _isLoading = true);
    final businesses = await DbHelper.getUserBusinesses(widget.user['id']);

    if (businesses.length == 1 && mounted) {
      // If only one business, auto-select and proceed
      _selectBusiness(businesses.first);
    } else {
      setState(() {
        _businesses = businesses;
        _isLoading = false;
      });
    }
  }

  void _selectBusiness(Map<String, dynamic> business) {
    Get.off(() => DashboardScreen(user: widget.user, business: business));
  }

  void _showCreateBusinessDialog() {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create New Business'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Business Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameController.text.isEmpty) return;
              final success = await DbHelper.createBusiness(
                nameController.text,
                widget.user['id'],
              );
              if (success) {
                if (!mounted) return;
                // ignore: use_build_context_synchronously
                Navigator.pop(context);
                _loadBusinesses();
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: 'Select Business',
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        showBackButton: false,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading...', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : _businesses.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('No businesses found.'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _showCreateBusinessDialog,
                    child: const Text('Create Business'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _businesses.length,
              itemBuilder: (context, index) {
                final business = _businesses[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.business,
                      color: Colors.deepPurple,
                    ),
                    title: Text(business['name']),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _selectBusiness(business),
                  ),
                );
              },
            ),
      floatingActionButton: !_isLoading && _businesses.isNotEmpty
          ? FloatingActionButton(
              onPressed: _showCreateBusinessDialog,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
