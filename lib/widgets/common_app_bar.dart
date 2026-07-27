import 'package:dms/theme/app_colors.dart';
import 'package:flutter/material.dart';

class CommonAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final bool showBackButton;
  final bool showHomeButton;
  final VoidCallback? onBackPressed;
  final VoidCallback? onHomePressed;
  final List<Widget>? extraActions;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? elevation;
  final bool centerTitle;
  final PreferredSizeWidget? bottom;
  final TextStyle? titleStyle;
  final double? leadingIconSize;
  final Color? leadingIconColor;
  final double? actionsIconSize;
  final Color? actionsIconColor;
  final IconData? backIcon;
  final IconData? homeIcon;

  const CommonAppBar({
    super.key,
    this.title,
    this.showBackButton = true,
    this.showHomeButton = false,
    this.onBackPressed,
    this.onHomePressed,
    this.extraActions,
    this.backgroundColor,
    this.foregroundColor,
    this.elevation,
    this.centerTitle = false,
    this.bottom,
    this.titleStyle,
    this.leadingIconSize,
    this.leadingIconColor,
    this.actionsIconSize,
    this.actionsIconColor,
    this.backIcon,
    this.homeIcon,
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final defaultBackIcon = backIcon ?? Icons.arrow_back_ios_new_rounded;
    final defaultHomeIcon = homeIcon ?? Icons.home_rounded;

    return AppBar(
      backgroundColor: backgroundColor ?? AppColors.primary,
      elevation: elevation ?? 0.5,
      foregroundColor: foregroundColor,
      centerTitle: centerTitle,
      bottom: bottom,
      leading: showBackButton
          ? IconButton(
              icon: Icon(
                defaultBackIcon,
                color: Colors.white,
                size: leadingIconSize ?? 20,
              ),
              onPressed: onBackPressed ?? () => Navigator.pop(context),
            )
          : null,
      title: title == null
          ? null
          : Text(
              title!,
              style: (titleStyle ??
                      const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ))
                  .copyWith(color: Colors.white),
            ),
      actions: [
        if (showHomeButton)
          IconButton(
            onPressed: onHomePressed,
            icon: Icon(
              defaultHomeIcon,
              color: Colors.white,
              size: actionsIconSize ?? 24,
            ),
            tooltip: 'Dashboard',
          ),
        ...?extraActions,
        const SizedBox(width: 8),
      ],
    );
  }
}
