/// Where the app gets its data: the in-memory sample data, or the real API.
///
/// The app on a phone uses the real server unless the build says otherwise
/// (`--dart-define=SARVAMED_SAMPLE_DATA=true`) or the tester switched to
/// sample data (long-press the version line on Account). Tests and the
/// default constructor use sample data.
class AppConfig {
  const AppConfig({
    this.useSampleData = true,
    this.apiBaseUrl = _apiFromEnv,
  });

  final bool useSampleData;
  final String apiBaseUrl;

  /// The build's choice, or null when the build didn't say.
  static const bool? buildSample =
      bool.hasEnvironment('SARVAMED_SAMPLE_DATA') ? bool.fromEnvironment('SARVAMED_SAMPLE_DATA') : null;

  /// Saved choice key in the key-value store: `sample` or `live`.
  static const dataSourceKey = 'data_source';

  static const String _apiFromEnv = String.fromEnvironment(
    'SARVAMED_API_URL',
    defaultValue: 'https://api.sarvamed.xyz/api/v1',
  );
}
