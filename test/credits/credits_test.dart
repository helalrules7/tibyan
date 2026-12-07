import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tibyan/features/content_extras/credits.dart';
import 'package:tibyan/features/content_extras/tafsir_library.dart';
import 'package:tibyan/features/mushaf/data/credits_service.dart';
import 'package:tibyan/features/mushaf/presentation/credits_bundled.g.dart';
import 'package:tibyan/features/mushaf/presentation/credits_registry.dart';
import 'package:tibyan/features/mushaf/presentation/source_names.dart';

/// The keys the code names (content.db sources, bundled sources, content
/// packs, the IslamHouse family). Each must have wording in credits.json.
const _referenced = [
  'seen-arabic-adhkar',
  'hisn-almuslim',
  'kfgqpc-qcf4-surah-names',
  'tanzil-uthmani',
  'tanzil-simple-clean',
  'tanzil-metadata',
  'quran-ws-hafs',
  'kfgqpc-hafs-2.0',
  'qurancom-images-1024',
  'quranenc-arabic-moyassar',
  'quranenc-arabic-mokhtasar',
  'quranenc-english-saheeh',
  'tanzil-en-pickthall',
  'tanzil-ar-jalalayn',
  'mp3quran',
  'quran-align-word-timing',
  'quranlab-word-timing',
  'shamarly-archive-org',
  'quranic-corpus',
  'nuqayah-almuyassar-gharib',
  'quranicaudio',
  'qul-timing',
  'forced-alignment-timing',
  ContentSources.nuqayahTafsirAudio,
  ContentSources.quranEncRwwadAudio,
  ContentSources.quranEncMokhtasar,
  ContentSources.quranpedia,
  ContentSources.jamiWajiz,
  ContentSources.quranEnc,
  ContentSources.hadeethEnc,
  ContentSources.islamHouse,
];

String _file(int version, {Map<String, Object?>? extra}) => jsonEncode({
  'version': version,
  'sources': {
    'quranenc-english-saheeh': {
      'ar': {
        'title': 'ع',
        'publisher': 'ن',
        'license': 'ر',
        'credit': 'سطر جديد{version}',
      },
      'en': {
        'title': 't',
        'publisher': 'p',
        'license': 'l',
        'credit': 'New line{version}',
      },
      'edition_version': '1.1.3',
    },
    'brand-new': {
      'ar': {
        'title': 'ع',
        'publisher': 'ن',
        'license': 'ر',
        'credit': 'مصدر جديد',
      },
      'en': {
        'title': 't',
        'publisher': 'p',
        'license': 'l',
        'credit': 'New source',
      },
      ...?extra,
    },
  },
});

void main() {
  tearDown(Credits.reset);

  group('bundled credits.json', () {
    final text = File('assets/config/credits.json').readAsStringSync();

    test('parses and follows the schema', () {
      final file = CreditsFile.parse(text);
      expect(file.version, greaterThanOrEqualTo(1));
    });

    test('the Dart constant matches the asset (tools/gen_credits_dart.py)', () {
      expect(bundledCreditsJson, text);
    });

    test('every referenced key has an entry in both languages', () {
      for (final key in [
        ..._referenced,
        for (final s in bundledSources) s.key,
        for (final s in tafsirLibrarySources) s.key,
      ]) {
        for (final lang in ['ar', 'en']) {
          expect(sourceText(key, lang), isNotNull, reason: '$key $lang');
        }
      }
    });

    test('logos, when set, are paths on our mirror', () {
      for (final e in CreditsFile.parse(text).sources.values) {
        if (e.logo != null) expect(CreditsFile.isLogoPath(e.logo!), isTrue);
      }
      expect(CreditsFile.isLogoPath('logos/a.png'), isTrue);
      expect(CreditsFile.isLogoPath('https://x.com/a.png'), isFalse);
      expect(CreditsFile.isLogoPath('logos/../a.png'), isFalse);
    });
  });

  group('QuranEnc format', () {
    test('source, name, version, publishing body', () {
      expect(
        contentCredit('quranenc-english-saheeh', 'ar'),
        'المصدر: QuranEnc.com · الترجمة الإنجليزية: صحيح إنترناشونال'
        ' · الإصدار 1.1.2 · جمعية خدمة المحتوى الإسلامي باللغات'
        ' (islamiccontent.org)',
      );
      expect(
        contentCredit(ContentSources.quranEncMokhtasar, 'en', version: '1.0.4'),
        'Source: QuranEnc.com · Al-Mukhtasar fi Tafsir al-Quran al-Karim in'
        ' English (Tafsir Center for Quranic Studies) · version 1.0.4'
        ' · Association for Serving Islamic Content in Languages'
        ' (islamiccontent.org)',
      );
    });

    test('no version known: the slot is left out', () {
      final line = contentCredit('quranenc-arabic-moyassar', 'ar');
      expect(line, isNot(contains('{version}')));
      expect(line, startsWith('المصدر: QuranEnc.com · التفسير الميسر'));
    });

    test('other lines keep the version appended', () {
      expect(
        contentCredit(ContentSources.jamiWajiz, 'en', version: '9.9'),
        endsWith(' · version 9.9'),
      );
      expect(contentCredit('no-such-key', 'ar'), 'no-such-key');
    });

    test('IslamHouse carries the material link', () {
      expect(
        islamHouseCredit('ar', 'https://islamhouse.com/ar/books/1/'),
        startsWith(
          'المصدر: IslamHouse.com · https://islamhouse.com/ar/books/1/',
        ),
      );
      expect(
        sourceText('hadeethenc', 'ar')!.credit,
        startsWith('المصدر: HadeethEnc.com'),
      );
    });
  });

  group('CreditsService', () {
    late Directory tmp;
    var now = DateTime.utc(2026, 12, 7, 10);
    setUp(() {
      tmp = Directory.systemTemp.createTempSync('credits');
      now = DateTime.utc(2026, 12, 7, 10);
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    CreditsService service(MockClient client) => CreditsService(
      client: client,
      supportDir: () async => tmp,
      now: () => now,
    );

    test(
      'overlays the server file: updates and adds, keeps the rest',
      () async {
        final requests = <http.Request>[];
        final s = service(
          MockClient((r) async {
            requests.add(r);
            return http.Response.bytes(utf8.encode(_file(5)), 200);
          }),
        );
        expect(await s.refresh(), isTrue);
        expect(requests.single.url.toString(), '${creditsBaseUrl}credits.json');
        expect(requests.single.method, 'GET');
        expect(requests.single.url.query, isEmpty);
        expect(
          contentCredit('quranenc-english-saheeh', 'en'),
          'New line · version 1.1.3',
        );
        expect(sourceText('brand-new', 'ar')!.credit, 'مصدر جديد');
        // Keys the server did not send keep the bundled line.
        expect(sourceText('tanzil-uthmani', 'ar'), isNotNull);
      },
    );

    test('at most once per day; the cache holds offline', () async {
      var calls = 0;
      final ok = service(
        MockClient((_) async {
          calls++;
          return http.Response.bytes(utf8.encode(_file(5)), 200);
        }),
      );
      await ok.refresh();
      expect(await ok.refresh(), isFalse);
      expect(calls, 1);

      Credits.reset();
      now = now.add(const Duration(hours: 25));
      final offline = service(
        MockClient((_) async => throw const SocketException('off')),
      );
      await offline.start();
      expect(
        contentCredit('quranenc-english-saheeh', 'en'),
        'New line · version 1.1.3',
      );
    });

    test(
      'bad files are ignored: schema, blank line, old version, 404',
      () async {
        final bad = [
          http.Response('not json', 200),
          http.Response(jsonEncode({'version': 5, 'sources': {}}), 200),
          http.Response.bytes(
            utf8.encode(_file(5).replaceFirst('مصدر جديد', ' ')),
            200,
          ),
          http.Response.bytes(utf8.encode(_file(0)), 200),
          http.Response.bytes(
            utf8.encode(_file(5, extra: {'logo': 'https://evil/x.png'})),
            200,
          ),
          http.Response('', 404),
        ];
        final before = contentCredit('quranenc-english-saheeh', 'en');
        for (final r in bad) {
          final s = service(MockClient((_) async => r));
          expect(await s.refresh(force: true), isFalse);
          expect(contentCredit('quranenc-english-saheeh', 'en'), before);
        }
        expect(
          await service(MockClient((_) async => throw TimeoutExceptionLike()))
              .refresh(force: true),
          isFalse,
        );
      },
    );

    test(
      'logo: downloaded once from our mirror and cached; missing → null',
      () async {
        final png = Uint8List.fromList([
          0x89,
          0x50,
          0x4E,
          0x47,
          13,
          10,
          26,
          10,
          0,
          0,
        ]);
        var calls = 0;
        final s = service(
          MockClient((r) async {
            if (r.url.path.endsWith('credits.json')) {
              return http.Response.bytes(
                utf8.encode(_file(5, extra: {'logo': 'logos/new.png'})),
                200,
              );
            }
            calls++;
            expect(r.url.toString(), '${creditsBaseUrl}logos/new.png');
            return http.Response.bytes(png, 200);
          }),
        );
        await s.refresh();
        expect((await s.logo('brand-new'))!.readAsBytesSync(), png);
        expect(await s.logo('brand-new'), isNotNull);
        expect(calls, 1);
        expect(await s.logo('tanzil-uthmani'), isNull);

        final broken = service(
          MockClient((r) async => http.Response('<html>', 200)),
        );
        File('${tmp.path}/credits/logos/new.png').deleteSync();
        expect(await broken.logo('brand-new'), isNull);
      },
    );
  });
}

class TimeoutExceptionLike implements Exception {}
