class AppConfig {
  AppConfig._();

  static const int zidMollaSalt = 650219;
  static const int zidMollaAgro = 650221;
  static const String currencySymbolBdt = '৳';

  static const Map<String, String> currencySymbols = {
    'BDT': currencySymbolBdt,
    'USD': '\$',
    'INR': '₹',
    'EUR': '€',
    'GBP': '£',
  };

  static String getCurrencySymbol(String? currency) {
    if (currency == null || currency.isEmpty) return currencySymbolBdt;
    final key = currency.trim().toUpperCase();
    return currencySymbols[key] ?? currencySymbolBdt;
  }
}
