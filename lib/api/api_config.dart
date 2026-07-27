import 'dart:io';

/// Public API **server root** (scheme + host + port), **without** a trailing `/api` path.
///
/// **Android emulator:** default `http://10.0.2.2:3000` reaches the PC that runs the API.
///
/// **Physical phone/tablet:** `10.0.2.2` does **not** work. Use your PC's LAN IP, same Wi-Fi:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.x.x:3000`
/// (example: if the API opens in the browser at `http://192.168.68.75:3000`, use that host).
///
/// **Windows/Linux/macOS desktop:** uses `http://localhost:3000` by default.
///
/// Routes like `/api/login` are appended automatically; if you set `.../api` by mistake,
/// [resolvedBaseUrl] strips it so you do not get `/api/api/...` and 404 "Not found".
///
/// Build with:
/// `flutter run --dart-define=API_BASE_URL=https://your-server.com --dart-define=API_KEY=your-secret`
///
/// Optional [API_KEY] must match server `API_KEY` if set in `.env`.
class ApiConfig {
  ApiConfig._();

  /// Returns the appropriate default base URL based on the platform.
  static String get _defaultBaseUrl {
    if (Platform.isAndroid) {
      return 'http://10.0.2.2:3000';
    }
    // Windows, Linux, macOS, iOS simulator
    return 'http://localhost:3000';
  }

  static String get baseUrl {
    const fromEnv = String.fromEnvironment('API_BASE_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _defaultBaseUrl;
  }

  static const String apiKey = String.fromEnvironment('API_KEY', defaultValue: '');

  /// Normalized server root: trims slashes and removes a mistaken trailing `/api`.
  static String get resolvedBaseUrl {
    var b = baseUrl.trim();
    b = b.replaceAll(RegExp(r'/+$'), '');
    if (b.toLowerCase().endsWith('/api')) {
      b = b.substring(0, b.length - 4);
    }
    return b;
  }
}
