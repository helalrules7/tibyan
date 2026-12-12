import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tibyan/features/khatma/data/activity_repository.dart';
import 'package:tibyan/features/khatma/khatma_providers.dart';
import 'package:tibyan/features/khatma/presentation/journal_screen.dart';

import '../tasmee/tasmee_test_env.dart';

void main() {
  late TasmeeTestData data;
  setUpAll(() => data = TasmeeTestData.open());
  tearDownAll(() => data.close());

  testWidgets('a tap on a shaded verse shows its note; «×» deletes it', (
    tester,
  ) async {
    final container = await tasmeeContainer(tester, data);
    final repo = container.read(activityRepositoryProvider);
    final note = (await tester.runAsync(
      () => repo.addReflection(
        surah: 2,
        ayah: 255,
        text: 'آية الكرسي',
        additionalVerses: const [(2, 256)],
      ),
    ))!;
    // A note on two verses shades both.
    expect(reflectionVerses(note), {(2, 255), (2, 256)});

    await tester.pumpWidget(
      tasmeeApp(
        container,
        Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () =>
                  showReflectionNotes(context, surah: 2, ayah: 256),
              child: const Text('open'),
            ),
          ),
        ),
        theme: tasmeeTheme(container),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    expect(find.byKey(const ValueKey('reflection-notes')), findsOneWidget);
    expect(find.text('آية الكرسي'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('reflection-remove-${note.uuid}')));
    await settle(tester);
    await tester.tap(find.text('احذف'));
    await settle(tester);
    final left = await tester.runAsync(() => repo.watchReflections().first);
    expect(left, isEmpty);
    // Nothing left: the sheet closes itself.
    expect(find.byKey(const ValueKey('reflection-notes')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
