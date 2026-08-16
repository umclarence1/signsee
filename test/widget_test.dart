import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:signify_ai/app/app.dart';
import 'package:signify_ai/core/widgets/status_views.dart';
import 'package:signify_ai/features/settings/application/app_settings_controller.dart';
import 'package:signify_ai/features/settings/data/app_settings_repository.dart';
import 'package:signify_ai/features/settings/domain/app_settings.dart';
import 'package:signify_ai/features/communication/domain/sign_recognition.dart';
import 'package:signify_ai/features/communication/presentation/widgets/sign_camera_panel.dart';

Future<AppSettingsController> createSettings({
  bool onboardingComplete = true,
}) async {
  final controller = AppSettingsController(
    MemorySettingsRepository(
      AppSettings(onboardingComplete: onboardingComplete),
    ),
  );
  await controller.load();
  return controller;
}

void main() {
  testWidgets('first launch shows and completes onboarding', (tester) async {
    final settings = await createSettings(onboardingComplete: false);
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));

    expect(find.text('Welcome to ClarityBridge'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 4'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Three kinds of support'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('How can we help?'), findsOneWidget);
    expect(settings.onboardingComplete, isTrue);
  });

  testWidgets('home presents four navigation sections and accessible actions', (
    tester,
  ) async {
    final settings = await createSettings();
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));

    expect(find.text('ClarityBridge'), findsOneWidget);
    expect(find.text('How can we help?'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Communicate'), findsOneWidget);
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('Autism'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Open Communicate'));
    await tester.pumpAndSettle();
    expect(find.text('Say or type a message'), findsOneWidget);
  });

  testWidgets('bottom navigation opens each placeholder module', (
    tester,
  ) async {
    final settings = await createSettings();
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));

    await tester.tap(find.text('Communicate'));
    await tester.pumpAndSettle();
    expect(find.text('Say or type a message'), findsOneWidget);

    await tester.tap(find.text('Documents'));
    await tester.pumpAndSettle();
    expect(find.text('Document assistance'), findsOneWidget);

    await tester.tap(find.text('Autism'));
    await tester.pumpAndSettle();
    expect(find.text('Picture board'), findsOneWidget);
  });

  testWidgets('communicate composer adds and clears a typed message', (
    tester,
  ) async {
    final settings = await createSettings();
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));
    await tester.tap(find.text('Communicate'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('communication-message-field')),
      'Hello there',
    );
    await tester.pump();
    final sendButton = find.byKey(const Key('send-message-button'));
    await tester.drag(
      find.byKey(const PageStorageKey<String>('Communicate')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(sendButton);
    await tester.pumpAndSettle();
    expect(find.text('Hello there'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('communication-message-field')),
          )
          .controller
          ?.text,
      isEmpty,
    );

    final clearButton = find.widgetWithText(TextButton, 'Clear');
    await tester.drag(
      find.byKey(const PageStorageKey<String>('Communicate')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(clearButton);
    await tester.pumpAndSettle();
    expect(find.text('Your conversation will appear here.'), findsOneWidget);
  });

  testWidgets('communicate switches to sign camera setup', (tester) async {
    final settings = await createSettings();
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));
    await tester.tap(find.text('Communicate'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign'));
    await tester.pumpAndSettle();
    expect(find.text('Camera is off'), findsOneWidget);
    expect(find.text('Set up camera'), findsOneWidget);
    expect(find.text('Ghanaian Sign Language'), findsOneWidget);
    expect(find.textContaining('Recognition will activate'), findsOneWidget);
  });

  testWidgets('sign recognition status exposes processing and error states', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SignRecognitionStatusCard(
            state: SignCameraState.processing,
            onRetry: () {},
          ),
        ),
      ),
    );
    expect(find.text('Recognizing your sign…'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SignRecognitionStatusCard(
            state: SignCameraState.error,
            error: 'Service unavailable.',
            onRetry: () {},
          ),
        ),
      ),
    );
    expect(find.text('Recognition unavailable'), findsOneWidget);
    expect(find.text('Service unavailable.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('sign result reports confidence and low-confidence guidance', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SignRecognitionStatusCard(
            state: SignCameraState.result,
            result: const SignRecognition(text: 'Help', confidence: 0.54),
            onRetry: () {},
          ),
        ),
      ),
    );

    expect(find.text('Help'), findsOneWidget);
    expect(find.text('Confidence: 54%'), findsOneWidget);
    expect(find.textContaining('Low confidence'), findsOneWidget);
  });

  testWidgets('communicate exposes separate input and output languages', (
    tester,
  ) async {
    final settings = await createSettings();
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));
    await tester.tap(find.text('Communicate'));
    await tester.pumpAndSettle();

    expect(find.text('Input language'), findsOneWidget);
    expect(find.text('Output language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Twi'), findsOneWidget);
  });

  testWidgets('settings opens and updates accessibility preferences', (
    tester,
  ) async {
    final settings = await createSettings();
    await tester.pumpWidget(ClarityBridgeApp(settings: settings));

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Accessibility'), findsOneWidget);

    await tester.tap(find.text('High contrast'));
    await tester.pumpAndSettle();
    expect(settings.highContrast, isTrue);
  });

  testWidgets('status views expose loading, error, and retry states', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LoadingView(message: 'Preparing')),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Preparing'), findsOneWidget);

    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ErrorView(
            message: 'Please check your connection.',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
