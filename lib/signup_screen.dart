import 'package:flutter/material.dart';
import 'api/api_routes.dart';
import '../widgets/common_app_bar.dart';

import '../utils/snackbar_helper.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _retypePasswordController = TextEditingController();
  bool _isLoading = false;
  int? _selectedBusinessId;
  List<Map<String, dynamic>> _businesses = [];

  @override
  void initState() {
    super.initState();
    _fetchBusinesses();
  }

  Future<void> _fetchBusinesses() async {
    final businesses = await DbHelper.getZBusinesses();
    final visibleBusinesses = businesses.where((b) => b['zid'] != 1).toList();
    if (mounted) {
      setState(() {
        _businesses = visibleBusinesses;
        if (_businesses.isNotEmpty) {
          _selectedBusinessId = _businesses.first['zid'] as int?;
        } else {
          _selectedBusinessId = null;
        }
      });
    }
  }

  Future<void> _signup() async {
    if (_nameController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty ||
        _retypePasswordController.text.isEmpty) {
      SnackBarHelper.showWarning('Please fill all fields');
      return;
    }

    if (_passwordController.text != _retypePasswordController.text) {
      SnackBarHelper.showWarning('Passwords do not match');
      return;
    }

    if (_selectedBusinessId == null) {
      SnackBarHelper.showWarning('Please select a business');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final success = await DbHelper.signup(
      _nameController.text.trim(),
      _emailController.text.trim(),
      _passwordController.text.trim(),
      _selectedBusinessId!,
    );

    setState(() {
      _isLoading = false;
    });

    if (success) {
      if (!mounted) return;
      SnackBarHelper.showSuccess('Account created! Please log in.');
      Navigator.pop(context); // Go back to login screen
    } else {
      if (!mounted) return;
      SnackBarHelper.showError(
        'Failed to create account (email might be taken)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: CommonAppBar(
        title: null,
        backgroundColor: Colors.transparent,
        elevation: 0,
        showBackButton: true,
        showHomeButton: false,
        leadingIconColor: const Color(0xFF1E293B),
        leadingIconSize: 20,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.person_add_rounded,
                  size: 64,
                  color: Color(0xFF6366F1),
                ),
                const SizedBox(height: 32),
                Text(
                  'Create Account',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displayLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Join the DMS network today',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 40),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildFieldLabel('Full Name'),
                        TextField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'John Doe',
                            prefixIcon: Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildFieldLabel('Email Address'),
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            hintText: 'name@example.com',
                            prefixIcon: Icon(Icons.email_outlined, size: 20),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildFieldLabel('Business'),
                        DropdownButtonFormField<int>(
                          initialValue: _selectedBusinessId,
                          decoration: const InputDecoration(
                            hintText: 'Select Business',
                            prefixIcon: Icon(Icons.business_rounded, size: 20),
                          ),
                          items: _businesses.map((b) {
                            return DropdownMenuItem<int>(
                              value: b['zid'] as int,
                              child: Text(b['xshort'].toString()),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedBusinessId = val;
                            });
                          },
                        ),
                        const SizedBox(height: 20),
                        _buildFieldLabel('Password'),
                        TextField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: '••••••••',
                            prefixIcon: Icon(
                              Icons.lock_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildFieldLabel('Confirm Password'),
                        TextField(
                          controller: _retypePasswordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: '••••••••',
                            prefixIcon: Icon(
                              Icons.lock_outline_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        ElevatedButton(
                          onPressed: _isLoading ? null : _signup,
                          child: _isLoading
                              ? const SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Create Account',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Already have an account? ',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Sign In',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _retypePasswordController.dispose();
    super.dispose();
  }
}
