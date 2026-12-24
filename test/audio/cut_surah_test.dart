import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tibyan/core/db/content_database.dart';
import 'package:tibyan/core/net/server.dart';
import 'package:tibyan/features/audio/recitation.dart';
import 'package:tibyan/core/theme/theme_registry.dart';

import 'player_test.dart' as player;

/// Mahmoud Abdulhakam, whose al-Ma'idah runs on for 54 minutes of silence
/// at the source; the mirror has the file without them.
const _reciter = ReciterRow(
  id: 19,
  nameAr: 'محمود عبد الحكم',
  nameEn: 'Mahmoud Abdulhakam',
  style: 'murattal',
  folderUrl: 'https://cdn.mp3quran.net/audio/mahmoud-abdulhakam/r1/',
  sourceId: 24,
  riwaya: 'hafs',
);
const _source = 'https://cdn.mp3quran.net/audio/mahmoud-abdulhakam/r1/005.mp3';
const _mirror = '$recitationMirror/audio/mahmoud-abdulhakam/r1/005.mp3';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => player.registry = await ThemeRegistry.load(rootBundle));
  final cut = cutSurahs[(19, 5)]!;

  test('a cut surah is fetched from the mirror, however fast the source', () {
    for (final sourceFirst in [false, true]) {
      expect(
        surahUrls(_reciter, 5, sourceFirst: sourceFirst).map((u) => '$u'),
        [_mirror],
      );
    }
    // Every other surah keeps both hosts, the faster first.
    expect(surahUrls(_reciter, 6, sourceFirst: true), hasLength(2));
    expect(cutSource(_reciter, 6), isNull);
    expect('${cutSource(_reciter, 5)!.$1}', _source);
  });

  group('download', () {
    late Directory root;
    setUp(() => root = Directory.systemTemp.createTempSync('cut'));
    tearDown(() => root.deleteSync(recursive: true));

    /// The mirror's hosts down; the source answers as [source] says.
    Future<List<http.Request>> run(
      Future<http.StreamedResponse> Function(http.BaseRequest) source, {
      int have = 0,
    }) async {
      final asked = <http.Request>[];
      final files = AudioFiles(root);
      if (have > 0) {
        final f = files.file(19, 5);
        f.parent.createSync(recursive: true);
        File('${f.path}.part').writeAsBytesSync(Uint8List(have));
      }
      await files.download(
        _reciter,
        5,
        client: MockClient.streaming((r, _) {
          if (isServerUrl(r.url)) throw const SocketException('down');
          asked.add(r as http.Request);
          return source(r);
        }),
      );
      return asked;
    }

    http.StreamedResponse part(int length) => http.StreamedResponse(
      Stream.value(Uint8List(length)),
      206,
      contentLength: length,
    );

    test('without the mirror, only the recitation is asked for', () async {
      final asked = await run((_) async => part(cut.bytes));
      expect('${asked.single.url}', _source);
      expect(asked.single.headers['Range'], 'bytes=0-${cut.bytes - 1}');
      expect(AudioFiles(root).file(19, 5).lengthSync(), cut.bytes);
    });

    test('and resumed up to the same byte', () async {
      final asked = await run((_) async => part(cut.bytes - 1000), have: 1000);
      expect(asked.single.headers['Range'], 'bytes=1000-${cut.bytes - 1}');
      expect(AudioFiles(root).file(19, 5).lengthSync(), cut.bytes);
    });

    test('a source that sends the whole file is refused', () async {
      await expectLater(
        run(
          (_) async => http.StreamedResponse(
            Stream.value(Uint8List(10)),
            200,
            contentLength: 10,
          ),
        ),
        throwsA(anything),
      );
      expect(AudioFiles(root).has(19, 5), isFalse);
    });
  });

  testWidgets('streamed from the source, it ends where the recitation does', (
    tester,
  ) async {
    final (c, audio) = await player.recitation();
    audio.down.addAll([primaryServerHost, fallbackServerHost]);
    await c.read(recitationProvider.notifier).play(5, reciter: _reciter);
    expect(audio.loads.map((l) => '${l.$1}'), [_mirror, _source]);
    expect(audio.ends, [null, cut.length]);
    expect(c.read(recitationProvider).error, isNull);
  });

  testWidgets('from the mirror, it plays to the end of the file', (
    tester,
  ) async {
    final (c, audio) = await player.recitation();
    await c.read(recitationProvider.notifier).play(5, reciter: _reciter);
    expect('${audio.loads.single.$1}', _mirror);
    expect(audio.ends.single, isNull);
  });
}
