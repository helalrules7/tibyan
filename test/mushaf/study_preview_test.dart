import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tibyan/features/mushaf/presentation/study_preview.dart';

void main() {
  test(
    'accepts the supported commands without opening on unrelated speech',
    () {
      expect(isTafsirVoiceCommand('افتح تفسير الآية!'), isTrue);
      expect(isTafsirVoiceCommand('Open Tafsir.'), isTrue);
      expect(isTafsirVoiceCommand('لا تفتح تفسير الآية'), isFalse);
    },
  );

  testWidgets('press to speak returns the command to open tafsir', (
    tester,
  ) async {
    const channel = MethodChannel('app.tibyan/study_voice');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'listen');
      return ['Open the verse explanation'];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    bool? open;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  open = await showVoiceStudyPreview(context),
              child: const Text('Voice'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Press and speak'));
    await tester.pumpAndSettle();

    expect(open, isTrue);
    expect(find.text('Press and speak'), findsNothing);
  });
}
