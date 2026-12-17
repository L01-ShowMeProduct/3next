import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'screens/quick_capture_flow.dart';
import 'services/capture_api.dart';
import 'widgets/design.dart';

/// DSN của Sentry, truyền lúc build bằng --dart-define=SENTRY_DSN=...
/// Để trống thì không gửi gì về đâu, nên khóa không nằm trong mã nguồn.
const _sentryDsn = String.fromEnvironment('SENTRY_DSN');

Future<void> main() async {
  if (_sentryDsn.isEmpty) {
    runApp(const ThreeNextApp());
    return;
  }
  await SentryFlutter.init((options) {
    options.dsn = _sentryDsn;
    options.environment = const String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'internal',
    );
    // Không gửi thông tin cá nhân, ảnh màn hình hay nội dung ghi chú.
    options.sendDefaultPii = false;
    options.attachScreenshot = false;
    options.tracesSampleRate = 0;
  }, appRunner: () => runApp(const ThreeNextApp()));
}

class ThreeNextApp extends StatelessWidget {
  const ThreeNextApp({super.key, this.api});

  final CaptureApi? api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '3Next',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: NextColors.blue,
          primary: NextColors.blue,
          onSurface: NextColors.navy,
        ),
        fontFamily: 'Inter',
        useMaterial3: true,
      ),
      home: QuickCaptureFlow(
        api:
            api ??
            CaptureApi(
              baseUrl: const String.fromEnvironment(
                'API_BASE_URL',
                defaultValue: 'http://10.0.2.2:3000',
              ),
            ),
      ),
    );
  }
}
