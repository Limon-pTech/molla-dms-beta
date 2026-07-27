import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'theme/app_theme.dart';
import 'login_screen.dart';
import 'api/api_routes.dart';
import 'services/update_service.dart';
import 'widgets/update_dialog.dart';

void main() async {
  Get.config(
    defaultTransition: Transition.noTransition,
    defaultOpaqueRoute: true,
    enableLog: false,
  );
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await DbHelper.initDb();
  } catch (e) {
    debugPrint('Failed to init DB: $e');
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Dealer Management System',
      debugShowCheckedModeBanner: false,
      defaultTransition: Transition.noTransition,
      transitionDuration: const Duration(milliseconds: 300),
      theme: AppTheme.theme,
      home: const AppRoot(),
    );
  }
}

/// Wraps the real home screen so we have a BuildContext that already
/// sits under GetMaterialApp's Navigator — required for showDialog to work.
/// Handles the update check on startup and periodically while the app is open.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    // Run after the first frame so the dialog has a valid Navigator context.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());

    // Re-check periodically while the app stays open.
    _updateTimer = Timer.periodic(
      const Duration(minutes: 30),
      (_) => _checkForUpdate(),
    );
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkForUpdate() async {
    final info = await UpdateService.checkForUpdate();
    if (info != null && mounted) {
      showUpdateDialog(context, info);
    }
  }

  @override
  Widget build(BuildContext context) {
    return const LoginScreen();
  }
}