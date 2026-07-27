import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String status;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final double? fontSize;
  final FontWeight? fontWeight;
  final Map<String, Color>? customColors;
  final String variant;

  const StatusBadge({
    super.key,
    required this.status,
    this.padding,
    this.borderRadius,
    this.fontSize,
    this.fontWeight,
    this.customColors,
    this.variant = 'outlined',
  });

  static const _colorGreen = Color.fromARGB(255, 0, 170, 113);
  static const _colorBlue = Color.fromARGB(255, 0, 100, 154);
  static const _colorGray = Color.fromARGB(255, 156, 163, 175);
  static const _colorYellow = Color.fromARGB(255, 216, 137, 1);
  static const _colorOrange = Color.fromARGB(255, 204, 99, 0);
  static const _colorRed = Color.fromARGB(255, 239, 68, 68);
  static const _colorPurple = Color.fromARGB(255, 111, 0, 185);
  static const _colorDefault = Color.fromARGB(255, 84, 95, 115);

  static const _defaultColors = {
    'submitted': _colorOrange,
    'requested': _colorOrange,
    'approved': _colorGreen,
    'rejected': _colorRed,
    'delivered': _colorBlue,
    'packed': _colorBlue,
    'pending': _colorPurple,
    'cancelled': _colorGray,
    'cancel': _colorRed,
    'completed': _colorGreen,
    'draft': _colorDefault,
    'open': _colorYellow,
    'present': _colorGreen,
    'absent': _colorRed,
    'leave': _colorYellow,
    'confirmed': _colorGreen,
    'invoiced': _colorGreen,
    'bank': _colorGreen,
    'cash': _colorPurple,
  };

  Color _getColor(String status) {
    final lower = status.toLowerCase();
    if (customColors != null && customColors!.containsKey(lower)) {
      return customColors![lower]!;
    }
    return _defaultColors[lower] ?? const Color.fromARGB(255, 84, 95, 115);
  }

  @override
  Widget build(BuildContext context) {
    final color = _getColor(status);
    final effectivePadding =
        padding ?? const EdgeInsets.symmetric(horizontal: 10, vertical: 3);
    final effectiveBorderRadius = borderRadius ?? BorderRadius.circular(5);

    if (variant == 'outlined') {
      return Container(
        alignment: Alignment.center,
        padding: effectivePadding,
        decoration: BoxDecoration(
          borderRadius: effectiveBorderRadius,
          border: Border.all(color: color.withValues(alpha: 0.7), width: 0.5),
          color: color.withValues(alpha: 0.08),
        ),
        child: Text(
          status,
          style: TextStyle(
            color: color,
            fontWeight: fontWeight ?? FontWeight.w500,
            fontSize: fontSize ?? 11,
            letterSpacing: 0.2,
          ),
        ),
      );
    }

    return Container(
      alignment: Alignment.center,
      padding: effectivePadding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: effectiveBorderRadius,
        border: Border.all(color: color.withValues(alpha: 0.05), width: 1),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: fontWeight ?? FontWeight.w500,
          fontSize: fontSize ?? 11,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
