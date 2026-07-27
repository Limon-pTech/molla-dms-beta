import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class ModalSheetHelper {
  static Future<T?> showSearchPicker<T>({
    required BuildContext context,
    required String title,
    required List<T> items,
    required Widget Function(BuildContext context, T item) itemBuilder,
    bool Function(T, String)? searchMatcher,
    String hintText = 'Search...',
    double heightFraction = 0.70,
    double? height,
    Color backgroundColor = Colors.transparent,
    Color sheetColor = Colors.white,
    bool showDragHandle = true,
    double topRadius = 20,
    bool safeArea = false,
    String emptyMessage = 'No results found',
    bool showDivider = true,
    double dividerHeight = 2,
    double dividerThickness = 0.8,
    double dividerIndent = 28,
    double dividerEndIndent = 28,
    Color dividerColor = const Color.fromARGB(255, 233, 233, 233),
    EdgeInsetsGeometry itemPadding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 6,
    ),
  }) {
    final searchController = TextEditingController();

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: backgroundColor,
      builder: (context) {
        Widget buildContent() {
          return StatefulBuilder(
            builder: (context, setModalState) {
              final query = searchController.text.trim().toLowerCase();
              final filtered = items.where((item) {
                if (searchMatcher != null) return searchMatcher(item, query);
                final text = item.toString().toLowerCase();
                return text.contains(query);
              }).toList();

              return Column(
                children: [
                  if (showDragHandle) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 25),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Color.fromARGB(255, 68, 68, 68),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: searchController,
                          style: const TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: hintText,
                            hintStyle: const TextStyle(fontSize: 14),
                            labelStyle: const TextStyle(fontSize: 14),
                            prefixIcon: const Icon(Icons.search, size: 22),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: Color.fromARGB(255, 206, 206, 206),
                                width: 0.8,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 0.8,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 14,
                            ),
                          ),
                          onChanged: (_) => setModalState(() {}),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              emptyMessage,
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.zero,
                            itemCount: filtered.length,
                            separatorBuilder: (context, _) => showDivider
                                ? Divider(
                                    height: dividerHeight,
                                    thickness: dividerThickness,
                                    indent: dividerIndent,
                                    endIndent: dividerEndIndent,
                                    color: dividerColor,
                                  )
                                : const SizedBox.shrink(),
                            itemBuilder: (context, index) => Padding(
                              padding: itemPadding.resolve(TextDirection.ltr),
                              child: itemBuilder(context, filtered[index]),
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        }

        if (safeArea) {
          return Container(
            decoration: BoxDecoration(
              color: sheetColor,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(topRadius),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: SizedBox(
                  height:
                      height ??
                      MediaQuery.of(context).size.height * heightFraction,
                  child: buildContent(),
                ),
              ),
            ),
          );
        }

        return Container(
          height: height ?? MediaQuery.of(context).size.height * heightFraction,
          decoration: BoxDecoration(
            color: sheetColor,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(topRadius),
            ),
          ),
          child: buildContent(),
        );
      },
    ).whenComplete(() => searchController.dispose());
  }
}
