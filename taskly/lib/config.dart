class AppConfig {
  // Cambia SOLO este valor cuando cambies de red / IP
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.247.249.177:3000',
  );

  static Uri uri(String path) => Uri.parse('$apiBaseUrl$path');
}
