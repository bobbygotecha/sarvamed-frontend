/// Where the app gets its data. Sample data lets every screen run before the
/// backend is ready; flip [useSampleData] off (or pass
/// `--dart-define=SARVAMED_SAMPLE_DATA=false`) to use the real API.
class AppConfig {
  const AppConfig({
    this.useSampleData = _sampleFromEnv,
    this.apiBaseUrl = _apiFromEnv,
  });

  final bool useSampleData;
  final String apiBaseUrl;

  static const bool _sampleFromEnv =
      bool.fromEnvironment('SARVAMED_SAMPLE_DATA', defaultValue: true);
  static const String _apiFromEnv = String.fromEnvironment(
    'SARVAMED_API_URL',
    defaultValue: 'https://api.sarvamed.in/api/v1',
  );
}
