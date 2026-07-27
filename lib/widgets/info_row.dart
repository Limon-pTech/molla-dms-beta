import 'package:flutter/material.dart';

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final double? labelWidth;
  final Color? labelColor;
  final Color? valueColor;
  final FontWeight? labelFontWeight;
  final FontWeight? valueFontWeight;
  final double fontSize;
  final double letterSpacing;
  final double spacing;
  final bool showColon;
  final EdgeInsetsGeometry? padding;
  final CrossAxisAlignment? crossAxisAlignment;

  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth,
    this.labelColor,
    this.valueColor,
    this.labelFontWeight,
    this.valueFontWeight,
    this.showColon = true,
    this.fontSize = 12.5,
    this.letterSpacing = 0.3,
    this.spacing = 6.0,
    this.padding,
    this.crossAxisAlignment,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveLabelColor =
        labelColor ?? const Color.fromARGB(255, 78, 78, 78);
    final effectiveValueColor =
        valueColor ?? const Color.fromARGB(255, 53, 53, 53);
    final effectiveLabelWeight = labelFontWeight ?? FontWeight.w500;
    final effectiveValueWeight = valueFontWeight ?? FontWeight.w500;
    final effectiveCrossAxis = crossAxisAlignment ?? CrossAxisAlignment.start;

    Widget labelWidget = Text(
      label,
      style: TextStyle(
        color: effectiveLabelColor,
        fontSize: fontSize,
        fontWeight: effectiveLabelWeight,
        letterSpacing: letterSpacing,
      ),
    );

    if (labelWidth != null) {
      labelWidget = SizedBox(width: labelWidth, child: labelWidget);
    }

    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Row(
        crossAxisAlignment: effectiveCrossAxis,
        children: [
          labelWidget,
          SizedBox(width: spacing),
          Expanded(
            child: Text(
              showColon ? ' :  $value' : value,
              style: TextStyle(
                color: effectiveValueColor,
                fontSize: fontSize,
                fontWeight: effectiveValueWeight,
                letterSpacing: letterSpacing,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
