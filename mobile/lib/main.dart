import 'package:flutter/material.dart';

import 'screens/quick_capture_flow.dart';
import 'services/capture_api.dart';
import 'widgets/design.dart';

void main() => runApp(const ThreeNextApp());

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
