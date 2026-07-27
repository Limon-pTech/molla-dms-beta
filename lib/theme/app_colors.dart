import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color.fromARGB(255, 21, 101, 192);
  static const primaryDark = Color.fromARGB(255, 17, 94, 182);
  static const secondary = Color.fromARGB(255, 23, 122, 204);
  static const headerCardBgPrimary = Color.fromARGB(255, 68, 7, 165);
  static const headerCardBgSecondary = Color.fromARGB(255, 83, 0, 216);
  static const accent = Color(0xFF4ADE80);
  static const light = Color(0xFF86EFAC);
  static const soft = Color(0xFFDCFCE7);
  static const white = Color(0xFFFFFFFF);
  static const text = Color(0xFF1F2937);
  static const teal = Color(0xFF0F766E);
  static const orange = Color(0xFFFF6600);

  static const appBarGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const headerContainerGradient = LinearGradient(
    colors: [headerCardBgPrimary, headerCardBgSecondary],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}
