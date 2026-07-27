import 'package:flutter/material.dart';

import '../config/app_config.dart';

class BusinessTypeBadge extends StatelessWidget {
  final int? zid;
  final String? label;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final double? fontSize;
  final FontWeight? fontWeight;
  final String variant;

  const BusinessTypeBadge({
    super.key,
    this.zid,
    this.label,
    this.color,
    this.padding,
    this.borderRadius,
    this.fontSize,
    this.fontWeight,
    this.variant = 'outlined',
  }) : assert(
         zid != null || (label != null && color != null),
         'Provide either zid or both label and color',
       );

  static const _colorGreen = Color.fromARGB(255, 0, 170, 113);
  static const _colorBlue = Color.fromARGB(255, 0, 100, 154);
  static const _colorDefault = Color.fromARGB(255, 84, 95, 115);

  static String _labelForZid(int? zid) {
    if (zid == AppConfig.zidMollaAgro) return 'Agro';
    if (zid == AppConfig.zidMollaSalt) return 'Salt';
    return '';
  }

  static Color _filledColorForZid(int? zid) {
    if (zid == AppConfig.zidMollaAgro) return _colorGreen;
    if (zid == AppConfig.zidMollaSalt) return _colorBlue;
    return _colorDefault;
  }

  static ({String label, Color border, Color text, Color background})
  _outlinedConfigForZid(int? zid) {
    if (zid == AppConfig.zidMollaAgro) {
      return (
        label: 'Agro',
        border: _colorGreen.withValues(alpha: 0.7),
        text: _colorGreen,
        background: _colorGreen.withValues(alpha: 0.08),
      );
    }
    if (zid == AppConfig.zidMollaSalt) {
      return (
        label: 'Salt',
        border: _colorBlue.withValues(alpha: 0.7),
        text: _colorBlue,
        background: _colorBlue.withValues(alpha: 0.08),
      );
    }
    return (
      label: _labelForZid(zid),
      border: _colorDefault.withValues(alpha: 0.7),
      text: _colorDefault,
      background: _colorDefault.withValues(alpha: 0.08),
    );
  }

  (String, Color) _resolveFilled() {
    if (zid != null) {
      return (_labelForZid(zid), _filledColorForZid(zid));
    }
    return (label!, color!);
  }

  ({String label, Color border, Color text, Color background})
  _resolveOutlined() {
    if (zid != null) {
      return _outlinedConfigForZid(zid);
    }
    final fallback = color ?? _colorDefault;
    return (
      label: label!,
      border: fallback,
      text: fallback,
      background: fallback.withValues(alpha: 0.05),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectivePadding =
        padding ?? const EdgeInsets.symmetric(horizontal: 9, vertical: 3);
    final effectiveBorderRadius = borderRadius ?? BorderRadius.circular(5);

    if (variant == 'outlined') {
      final cfg = _resolveOutlined();
      return Container(
        alignment: Alignment.center,
        padding: effectivePadding,
        decoration: BoxDecoration(
          borderRadius: effectiveBorderRadius,
          border: Border.all(color: cfg.border, width: 0.5),
          color: cfg.background,
        ),
        child: Text(
          cfg.label,
          style: TextStyle(
            color: cfg.text,
            fontWeight: fontWeight ?? FontWeight.w500,
            fontSize: fontSize ?? 11,
            letterSpacing: 0.2,
          ),
        ),
      );
    }

    final (resolvedLabel, resolvedColor) = _resolveFilled();
    return Container(
      alignment: Alignment.center,
      padding: effectivePadding,
      decoration: BoxDecoration(
        color: resolvedColor.withValues(alpha: 0.09),
        borderRadius: effectiveBorderRadius,
        border: Border.all(
          color: resolvedColor.withValues(alpha: 0.05),
          width: 1,
        ),
      ),
      child: Text(
        resolvedLabel,
        style: TextStyle(
          color: resolvedColor,
          fontWeight: fontWeight ?? FontWeight.w500,
          fontSize: fontSize ?? 11,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
