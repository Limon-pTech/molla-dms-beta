class CommonUtils {
  static String formatNumber(dynamic value) {
    final num numValue = value is num
        ? value
        : double.tryParse(value.toString()) ?? 0;
    return numValue
        .toStringAsFixed(2)
        .replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+\.)'),
          (Match m) => '${m[1]},',
        );
  }

  static String _formatTimePart(int value) => value.toString().padLeft(2, '0');

  static String formatDate(dynamic date, {bool use24Hour = true}) {
    if (date == null) return 'N/A';
    final DateTime parsed = date is String
        ? DateTime.tryParse(date) ?? DateTime.now()
        : date;
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year}';
  }

  static String formatDateTime(dynamic date, {bool use24Hour = false}) {
    if (date == null) return 'N/A';
    final DateTime parsed = date is String
        ? DateTime.tryParse(date) ?? DateTime.now()
        : date;
    final String timePart = use24Hour
        ? '${_formatTimePart(parsed.hour)}:${_formatTimePart(parsed.minute)}'
        : '${_formatTimePart(parsed.hour == 0 ? 12 : (parsed.hour > 12 ? parsed.hour - 12 : parsed.hour))}:${_formatTimePart(parsed.minute)} ${parsed.hour >= 12 ? 'PM' : 'AM'}';
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}/${parsed.year} $timePart';
  }
}
