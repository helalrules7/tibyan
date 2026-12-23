import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tibyan/features/mushaf/data/riwaya_data.dart';
import 'package:tibyan/features/mushaf/data/riwaya_quarters.dart';

void main() {
  const ids = ['warsh', 'qalun', 'douri', 'shubah'];

  test('each riwaya has its 240 quarters, in order', () {
    for (final id in ids) {
      final starts = riwayaQuarterStarts(id)!;
      expect(starts, hasLength(240), reason: id);
      expect(starts.first, (1, 1));
      for (var i = 1; i < 240; i++) {
        final (a, b) = (starts[i - 1], starts[i]);
        expect(a.$1 < b.$1 || (a.$1 == b.$1 && a.$2 < b.$2), isTrue);
      }
    }
    expect(riwayaQuarterStarts('hafs'), isNull);
    // Where the printed mushafs differ from Hafs, whose second quarter
    // starts at 2:26.
    expect(riwayaQuarterStarts('warsh')![1], (2, 25));
    expect(riwayaQuarterStarts('shubah')![1], (2, 26));
  });

  // `RIWAYA_PACKS=<dir>` with <riwaya>/riwaya.json.xz of the page packs:
  // every quarter starts at a sign of the text, a surah, or a verse whose
  // sign the text leaves out though the print has it (Qalun).
  final packs = Platform.environment['RIWAYA_PACKS'];
  test('the quarters are at the printed signs', () async {
    for (final id in ids) {
      final data = await RiwayaData.load(Directory('$packs/$id'));
      final bare = [
        for (final (surah, ayah) in riwayaQuarterStarts(id)!)
          if (ayah != 1 && !data.verse(surah, ayah)!.text.contains('۞'))
            (surah, ayah),
      ];
      expect(
        bare,
        id == 'qalun' ? [(39, 50), (55, 59), (65, 12), (81, 15)] : isEmpty,
        reason: id,
      );
      expect(data.hizbStarts(), hasLength(60), reason: id);
      expect({
        for (final v in data.verses) data.quarterOf(v.surah, v.ayah),
      }, hasLength(240));
    }
  }, skip: packs == null);
}
