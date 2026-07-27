import 'dart:ui';
import 'package:dms/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DialogHelper {
  /// Shows a dialog with a blurred background effect
  ///
  /// [barrierColor] - The color of the barrier behind the dialog (default: semi-transparent black)
  /// [blurSigma] - The blur intensity (default: 3.0)
  /// [barrierDismissible] - Whether tapping outside dismisses the dialog (default: true)
  static Future<T?> showBlurredDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    Color barrierColor = const Color.fromARGB(120, 0, 0, 0),
    double blurSigma = 3.0,
    Duration transitionDuration = const Duration(milliseconds: 0),
  }) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrierColor,
      transitionDuration: transitionDuration,
      pageBuilder: (context, animation, secondaryAnimation) {
        return Stack(
          fit: StackFit.expand,
          children: [
            // Blurred background - use IgnorePointer to let taps pass through to barrier
            IgnorePointer(
              ignoring: true,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: const SizedBox.expand(),
              ),
            ),
            // Dialog centered
            Center(
              child: Material(
                color: Colors.transparent,
                child: builder(context),
              ),
            ),
          ],
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }

  static Future<T?> showSearchDialog<T>({
    required BuildContext context,
    required String title,
    required String hintText,
    required Future<void> Function(String) search,
    required List<T> Function() items,
    required String Function(T) titleBuilder,
    required String Function(T) subtitleBuilder,
    required ValueChanged<T> onSelected,
    Future<void> Function()? loadInitial,
    Color headerColor = AppColors.primaryDark,
    String emptyText = 'No results found',
    bool showSubtitle = true,
  }) {
    final searchController = TextEditingController();
    loadInitial?.call();

    return showBlurredDialog<T>(
      context: context,
      blurSigma: 5.0,
      barrierColor: const Color.fromARGB(120, 0, 0, 0),
      builder: (dialogContext) {
        final screenHeight = MediaQuery.of(dialogContext).size.height;

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 48,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: screenHeight - 100,
              minHeight: screenHeight - 100,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(17, 8, 17, 13),
                  decoration: BoxDecoration(
                    color: headerColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(5),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 21,
                            ),
                            onPressed: () => Navigator.pop(dialogContext),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        controller: searchController,
                        autofocus: false,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          hintText: hintText,
                          hintStyle: const TextStyle(fontSize: 13),
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 0,
                          ),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(5),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onChanged: (value) {
                          if (value.trim().isEmpty) {
                            loadInitial?.call();
                          } else {
                            search(value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: Obx(() {
                    final results = items();
                    if (results.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 56,
                              color: Colors.grey.shade300,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              emptyText,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (_, index) {
                        final item = results[index];

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 0,
                            ),
                            title: Text(
                              titleBuilder(item),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: showSubtitle
                                ? Text(
                                    subtitleBuilder(item),
                                    style: const TextStyle(fontSize: 12),
                                  )
                                : null,
                            onTap: () {
                              onSelected(item);
                              Navigator.pop(dialogContext, item);
                            },
                          ),
                        );
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(searchController.dispose);
  }

  /// Shows a simple alert dialog with blurred background
  static Future<T?> showAlertDialog<T>({
    required BuildContext context,
    required String title,
    required String message,
    String confirmText = 'OK',
    String? cancelText,
    bool barrierDismissible = true,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    Color barrierColor = const Color.fromARGB(120, 0, 0, 0),
    double blurSigma = 5.0,
  }) {
    return showBlurredDialog<T>(
      context: context,
      barrierColor: barrierColor,
      blurSigma: blurSigma,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(title),
        content: Text(message),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        actions: [
          if (cancelText != null)
            TextButton(
              onPressed: () {
                onCancel?.call();
                Navigator.pop(context);
              },
              child: Text(cancelText),
            ),
          TextButton(
            onPressed: () {
              onConfirm?.call();
              Navigator.pop(context);
            },
            child: Text(confirmText),
          ),
        ],
      ),
    );
  }
}
