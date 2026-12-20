import 'package:integration_test/integration_test_driver.dart';

/// Profile-mode driver for runtime performance tests (`run-tests.sh --perf`).
///
/// Copy this file once into your Flutter project at `test_driver/perf_driver.dart`.
/// It captures `binding.traceAction(..., reportKey: 'perf_summary')` output and
/// writes `build/perf_summary.json` for slim parsing without flooding LLM context.
Future<void> main() {
  return integrationDriver(
    responseDataCallback: (data) async {
      if (data != null) {
        await writeResponseData(
          data,
          destinationDirectory: 'build',
          testOutputFilename: 'perf_summary',
        );
      }
    },
  );
}
