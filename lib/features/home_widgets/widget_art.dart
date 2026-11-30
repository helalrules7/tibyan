// The home screen widgets in the app's interface look («شكل الواجهة»).
//
// RemoteViews (Android) and WidgetKit (iOS, macOS) cannot run the look's
// painters, so the app draws each widget's frame as a picture: «الزليج»
// (approved 30 Nov 2026), a panel of interlaced eight-point stars with a
// star medallion and a double rule, in the look's own colours, with the
// labels, the buttons and the shortcuts' star tiles.
// What changes from day to day (the verse, the portion, the count) is not
// in the picture: each picture comes with a spec of slots, where and how
// that text goes, and the widget draws the day's text into them from the
// entries the app writes ahead. The day rolls over without the app, and
// the frame is drawn again only when the language or the look changes.
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/theme/interface_style.dart';
import '../../core/theme/theme_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'zellige.dart';

/// The pictures' version: a change to the art draws them all again.
const widgetArtVersion = 3;

/// What a picture is drawn for. [actionsDone]: the shortcuts with today's
/// portion marked read. [prayer]: «الصلاة القادمة».
enum WidgetFace { verse, khatma, tasbih, actions, actionsDone, prayer }

/// The shapes drawn: a square (iOS small, Android 2×2), a wide one (iOS
/// medium, Android 4×2) and, for the verse, a large one (iOS large,
/// Android 4×4). A widget of another size shows the nearer one, scaled.
enum WidgetShape {
  small(Size(170, 170)),
  medium(Size(364, 170)),
  large(Size(364, 382));

  const WidgetShape(this.size);
  final Size size;
}

/// The shapes [face] is drawn in: the large one only for the verse.
List<WidgetShape> widgetShapesFor(WidgetFace face) => face == WidgetFace.verse
    ? WidgetShape.values
    : const [WidgetShape.small, WidgetShape.medium];

/// The looks the pictures are drawn in: each interface style, light and
/// night (what a widget can be set to), and the app's own when it is
/// «أبيض زاهي» or black.
List<(InterfaceStyle, ThemeModeId)> widgetVariants(
  InterfaceStyle appStyle,
  ThemeModeId appMode,
) => [
  for (final s in InterfaceStyle.values)
    for (final m in const [ThemeModeId.light, ThemeModeId.night]) (s, m),
  if (appMode == ThemeModeId.white || appMode == ThemeModeId.black)
    (appStyle, appMode),
];

/// `handasi_night`: how the widgets name a look (`wl_app`, the pictures).
String widgetVariantKey(InterfaceStyle style, ThemeModeId mode) =>
    '${style.name}_${mode.name}';

/// The key a picture's spec is written under: `wl_verse_medium_handasi_light`.
String widgetArtKey(
  WidgetFace face,
  WidgetShape shape,
  InterfaceStyle style,
  ThemeModeId mode,
) => 'wl_${face.name}_${shape.name}_${widgetVariantKey(style, mode)}';

UiLook widgetLook(InterfaceStyle style, ThemeModeId mode) => UiLook.of(
  style,
  night: !mode.isLight,
  white: mode == ThemeModeId.white,
  black: mode == ThemeModeId.black,
);

/// Where the widget draws one piece of the day's text (or the progress
/// bar), in the picture's own units.
class WidgetSlot {
  const WidgetSlot(
    this.id,
    this.rect, {
    this.quran = false,
    this.size = 12,
    this.min = 8,
    this.weight = 400,
    required this.color,
    this.track,
    this.center = false,
    this.lines = 1,
  });

  /// `text`, `ref`, `surah`, `num`, `portion`, `day`, `bar`, `dhikr`,
  /// `count`: what the widget puts here.
  final String id;
  final Rect rect;

  /// The mushaf's face (UthmanicHafs) instead of the interface's (Changa).
  final bool quran;

  /// The text's size and the least it may shrink to so that it fits.
  final double size, min;
  final int weight;
  final Color color;

  /// The bar's track; set for the progress bar only.
  final Color? track;
  final bool center;
  final int lines;

  Map<String, Object> toJson(Size s) => {
    'id': id,
    'x': rect.left / s.width,
    'y': rect.top / s.height,
    'w': rect.width / s.width,
    'h': rect.height / s.height,
    'font': quran ? 'quran' : 'ui',
    // Sizes as a share of the height, so they scale with the picture.
    'size': size / s.height,
    'min': min / s.height,
    'weight': weight,
    'color': _hex(color),
    if (track != null) 'track': _hex(track!),
    'align': center ? 'center' : 'start',
    'lines': lines,
  };
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

/// One widget's picture: what to draw, the slots for the day's text, and
/// where its buttons are (`button`, `count`, `t0` … `t3`).
class WidgetArt {
  const WidgetArt({
    required this.size,
    required this.rtl,
    required this.art,
    required this.slots,
    required this.taps,
    required this.ground,
  });

  final Size size;

  /// The look's ground: a widget of another shape shows the picture whole
  /// on it rather than stretched.
  final Color ground;
  final bool rtl;
  final Widget art;
  final List<WidgetSlot> slots;
  final Map<String, Rect> taps;

  /// The spec the widgets read; [file] is the picture's file name.
  String spec(String file) => jsonEncode({
    'v': widgetArtVersion,
    'file': file,
    'rtl': rtl,
    'aspect': size.width / size.height,
    'ground': _hex(ground),
    'slots': [for (final s in slots) s.toJson(size)],
    'taps': {
      for (final MapEntry(key: k, value: r) in taps.entries)
        k: [
          r.left / size.width,
          r.top / size.height,
          r.width / size.width,
          r.height / size.height,
        ],
    },
  });
}

TextStyle _ui(
  double size,
  Color color, {
  FontWeight weight = FontWeight.w600,
}) => TextStyle(
  fontFamily: 'Changa',
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: 1.2,
);

/// The picture of [face] in [look], with its words in [l]. The verse
/// widget is always right to left (the verse is Arabic); the others follow
/// the app's language.
WidgetArt buildWidgetArt(
  WidgetFace face,
  WidgetShape shape,
  UiLook look,
  AppLocalizations l,
) {
  final rtl = face == WidgetFace.verse || l.localeName == 'ar';
  return _Builder(face, shape, look, l, rtl).build();
}

class _Builder {
  _Builder(this.face, this.shape, this.look, this.l, this.rtl);

  final WidgetFace face;
  final WidgetShape shape;
  final UiLook look;
  final AppLocalizations l;
  final bool rtl;

  final _layers = <Widget>[];
  final _slots = <WidgetSlot>[];
  final _taps = <String, Rect>{};

  Size get size => shape.size;
  bool get small => shape == WidgetShape.small;
  bool get large => shape == WidgetShape.large;

  // The Zellige's colours, from the look: the face on its surface, the
  // panel on its ground, the lattice and the stars in its gold (teal in
  // «هندسي»).
  Color get face0 => look.surface;
  Color get panel => look.bg;
  Color get ink => look.ink;
  Color get sub => look.sub;
  // «هندسي» draws its Zellige in its own teal; the others in their gold.
  Color get gold => look.isHandasi ? look.accent : look.gold;
  Color get goldText => look.isHandasi ? look.accent : look.goldText;

  /// [start] from the reading side: the right in Arabic.
  Rect _at(double start, double top, double width, double height) =>
      Rect.fromLTWH(
        rtl ? size.width - start - width : start,
        top,
        width,
        height,
      );

  /// [r], given as if the reading side were the left, mirrored for right
  /// to left.
  Rect _side(Rect r) => rtl
      ? Rect.fromLTRB(
          size.width - r.right,
          r.top,
          size.width - r.left,
          r.bottom,
        )
      : r;

  void _put(Rect r, Widget child) =>
      _layers.add(Positioned.fromRect(rect: r, child: child));

  void _paint(Rect r, CustomPainter p) => _put(r, CustomPaint(painter: p));

  void _text(
    Rect r,
    String text,
    double size,
    Color color, {
    FontWeight weight = FontWeight.w600,
    TextAlign? align,
  }) => _put(
    r,
    Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: _ui(size, color, weight: weight),
    ),
  );

  WidgetArt build() {
    _layers.add(Positioned.fill(child: ColoredBox(color: face0)));
    switch (face) {
      case WidgetFace.verse:
        _verse();
      case WidgetFace.khatma:
        _khatma();
      case WidgetFace.tasbih:
        _tasbih();
      case WidgetFace.actions:
      case WidgetFace.actionsDone:
        _actions();
      case WidgetFace.prayer:
        _prayer();
    }
    final art = MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Theme(
          data: ThemeData(extensions: [look]),
          child: SizedBox.fromSize(
            size: size,
            child: Stack(children: _layers),
          ),
        ),
      ),
    );
    return WidgetArt(
      size: size,
      rtl: rtl,
      art: art,
      slots: _slots,
      taps: _taps,
      ground: face0,
    );
  }

  /// A band of Zellige across the top, [height] high, with its double rule.
  void _band(double height) {
    final r = Rect.fromLTWH(0, 0, size.width, height);
    _put(r, ColoredBox(color: panel));
    _paint(r, ZelligeLattice(gold.withValues(alpha: .38)));
    _paint(Rect.fromLTWH(0, height - .5, size.width, 6), ZelligeRule(gold));
  }

  /// A panel of Zellige at the end of the reading line, [width] wide; its
  /// box.
  Rect _panel(double width) {
    final r = _side(Rect.fromLTWH(size.width - width, 0, width, size.height));
    _put(r, ColoredBox(color: panel));
    _paint(r, ZelligeLattice(gold.withValues(alpha: .38)));
    _paint(
      Rect.fromLTWH(rtl ? r.right - .5 : r.left - 5.5, 0, 6, size.height),
      ZelligeRule(gold, vertical: true),
    );
    return r;
  }

  /// A star medallion of radius [r] at [c]; its box.
  Rect _star(Offset c, double r, {Color? fill, double width = 1.3}) {
    final box = Rect.fromCircle(center: c, radius: r);
    _paint(box, ZelligeStar(fill: fill ?? face0, stroke: gold, width: width));
    return box;
  }

  /// The round play button: a gold ring with the play mark; its box.
  Rect _play(Rect box) {
    _put(
      box,
      DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: face0,
          border: Border.all(color: gold, width: 1),
        ),
        child: Icon(
          Icons.play_arrow_rounded,
          size: box.height * .55,
          color: goldText,
        ),
      ),
    );
    return box;
  }

  /// A pill with a gold edge: [icon] then [text].
  void _pill(Rect r, String text, {IconData? icon}) => _put(
    r,
    DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(r.height / 2),
        border: Border.all(color: gold, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: goldText),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _ui(13, goldText, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );

  /// The verse: its number in the star of a Zellige band (small, large) or
  /// panel (medium), the verse in the mushaf's face, the surah, and play.
  void _verse() {
    switch (shape) {
      case WidgetShape.small:
        _band(60);
        final star = _star(Offset(size.width / 2, 30), 21);
        _slots.add(
          WidgetSlot(
            'num',
            star.deflate(7),
            size: 13,
            weight: 700,
            color: goldText,
            center: true,
          ),
        );
        _slots.add(
          WidgetSlot(
            'text',
            Rect.fromLTRB(14, 68, size.width - 14, 132),
            quran: true,
            size: 14.5,
            min: 9,
            color: ink,
            lines: 3,
          ),
        );
        final button = _play(_at(size.width - 14 - 26, 136, 26, 26));
        _taps['button'] = button;
        _slots.add(
          WidgetSlot(
            'surah',
            _at(16, 140, size.width - 62, 18),
            size: 11,
            color: sub,
          ),
        );
      case WidgetShape.medium:
        final p = _panel(120);
        final star = _star(Offset(p.center.dx, 70), 34);
        _slots.add(
          WidgetSlot(
            'num',
            Rect.fromLTWH(star.left, star.center.dy - 16, star.width, 24),
            size: 21,
            weight: 700,
            color: goldText,
            center: true,
          ),
        );
        _text(
          Rect.fromLTWH(star.left, star.center.dy + 7, star.width, 14),
          l.widgetAyahWord,
          10,
          sub,
          weight: FontWeight.w400,
          align: TextAlign.center,
        );
        // Under the star, at the bottom of the panel: where Android's tap
        // for it is (wl_foot_end).
        final button = _play(
          Rect.fromCenter(
            center: Offset(p.center.dx, 142),
            width: 30,
            height: 30,
          ),
        );
        _taps['button'] = button;
        _text(_at(20, 14, 200, 16), l.verseOfDayTitle, 11, goldText);
        _slots.add(
          WidgetSlot(
            'text',
            _at(20, 34, size.width - 160, 94),
            quran: true,
            size: 18,
            min: 10,
            color: ink,
            lines: 3,
          ),
        );
        _slots.add(
          WidgetSlot(
            'surah',
            _at(20, 136, size.width - 160, 18),
            size: 12,
            color: sub,
          ),
        );
      case WidgetShape.large:
        _band(124);
        final star = _star(Offset(size.width / 2, 62), 40, width: 1.5);
        _slots.add(
          WidgetSlot(
            'num',
            Rect.fromLTWH(star.left, star.center.dy - 19, star.width, 30),
            size: 26,
            weight: 700,
            color: goldText,
            center: true,
          ),
        );
        _text(
          Rect.fromLTWH(star.left, star.center.dy + 10, star.width, 14),
          l.widgetAyahWord,
          10,
          sub,
          weight: FontWeight.w400,
          align: TextAlign.center,
        );
        _slots.add(
          WidgetSlot(
            'surah',
            Rect.fromLTWH(30, 140, size.width - 60, 20),
            size: 15,
            weight: 700,
            color: goldText,
            center: true,
          ),
        );
        _slots.add(
          WidgetSlot(
            'text',
            Rect.fromLTWH(26, 168, size.width - 52, 140),
            quran: true,
            size: 25,
            min: 12,
            color: ink,
            center: true,
            lines: 5,
          ),
        );
        final button = Rect.fromCenter(
          center: Offset(size.width / 2, size.height - 43),
          width: 128,
          height: 38,
        );
        _pill(button, l.widgetListen, icon: Icons.play_arrow_rounded);
        _taps['button'] = button;
    }
  }

  /// Today's portion: the khatma's share as a ring around the panel's star
  /// (medium) or in the band's star with a bar (small).
  void _khatma() {
    final track = gold.withValues(alpha: .22);
    if (small) {
      _band(60);
      final star = _star(Offset(size.width / 2, 30), 21);
      _slots.add(
        WidgetSlot(
          'pct',
          star.deflate(6),
          size: 12,
          weight: 700,
          color: goldText,
          center: true,
        ),
      );
      _slots.add(
        WidgetSlot(
          'portion',
          _at(14, 68, size.width - 28, 50),
          size: 17,
          min: 10,
          weight: 700,
          color: ink,
          lines: 2,
        ),
      );
      _slots.add(
        WidgetSlot(
          'bar',
          Rect.fromLTRB(16, 132, size.width - 16, 136),
          color: gold,
          track: track,
        ),
      );
      _slots.add(
        WidgetSlot(
          'day',
          _at(16, 142, size.width - 32, 16),
          size: 11,
          color: sub,
        ),
      );
      _taps['button'] = Offset.zero & size;
      return;
    }
    final p = _panel(120);
    // The ring's track under the star; its share is drawn by the widget.
    final ring = Rect.fromCircle(center: p.center, radius: 45);
    _slots.add(WidgetSlot('ring', ring, color: gold, track: track));
    final star = _star(p.center, 31);
    _slots.add(
      WidgetSlot(
        'pct',
        star.deflate(8),
        size: 14,
        weight: 700,
        color: goldText,
        center: true,
      ),
    );
    _text(_at(20, 14, 200, 16), l.widgetTodayWird, 11, goldText);
    _slots.add(
      WidgetSlot(
        'portion',
        _at(20, 38, size.width - 160, 74),
        size: 24,
        min: 12,
        weight: 700,
        color: ink,
        lines: 2,
      ),
    );
    _slots.add(
      WidgetSlot(
        'day',
        _at(20, 134, size.width - 160, 18),
        size: 12,
        color: sub,
      ),
    );
    _taps['button'] = Offset.zero & size;
  }

  /// The misbaha: the star is the bead (a tap counts), the count large
  /// beside it, the dhikr in the mushaf's face.
  void _tasbih() {
    if (small) {
      _band(60);
      final bead = _star(Offset(size.width / 2, 30), 21);
      _put(bead, Icon(Icons.add_rounded, size: 20, color: goldText));
      _taps['count'] = bead.inflate(6);
      _slots.add(
        WidgetSlot(
          'count',
          Rect.fromLTWH(10, 66, size.width - 20, 46),
          size: 36,
          min: 16,
          weight: 700,
          color: ink,
          center: true,
        ),
      );
      _slots.add(
        WidgetSlot(
          'dhikr',
          Rect.fromLTWH(12, 114, size.width - 24, 46),
          quran: true,
          size: 15,
          min: 9,
          color: ink,
          center: true,
          lines: 2,
        ),
      );
      return;
    }
    final p = _panel(120);
    final bead = _star(p.center, 36);
    _put(bead, Icon(Icons.add_rounded, size: 30, color: goldText));
    _taps['count'] = p;
    _text(_at(20, 14, 200, 16), l.sectionTasbih, 11, goldText);
    _slots.add(
      WidgetSlot(
        'dhikr',
        _at(20, 34, size.width - 160, 62),
        quran: true,
        size: 18,
        min: 10,
        color: ink,
        lines: 2,
      ),
    );
    _slots.add(
      WidgetSlot(
        'count',
        _at(20, 104, size.width - 160, 50),
        size: 38,
        min: 16,
        weight: 700,
        color: ink,
      ),
    );
  }

  /// The shortcuts: four star tiles on a light lattice; «قرأت الورد» is
  /// filled once today's portion is read.
  void _actions() {
    final done = face == WidgetFace.actionsDone;
    _paint(Offset.zero & size, ZelligeLattice(gold.withValues(alpha: .14)));
    // The home screen's own icons for these sections.
    final tiles = [
      (Icons.menu_book_outlined, l.widgetTileContinue),
      (Icons.headphones_outlined, l.widgetTileListen),
      (Icons.search, l.widgetTileSearch),
      done
          ? (Icons.check_rounded, l.widgetTileDone)
          : (Icons.task_alt_outlined, l.widgetTileRead),
    ];
    final columns = small ? 2 : 4;
    final rows = small ? 2 : 1;
    final w = size.width / columns;
    final h = size.height / rows;
    final r = small ? 22.0 : 30.0;
    for (var i = 0; i < 4; i++) {
      final cell = _at((i % columns) * w, (i ~/ columns) * h, w, h);
      _taps['t$i'] = cell;
      final c = Offset(cell.center.dx, cell.top + h * (small ? .40 : .37));
      final filled = done && i == 3;
      _star(c, r, fill: filled ? gold : panel);
      _put(
        Rect.fromCircle(center: c, radius: r),
        Icon(
          tiles[i].$1,
          size: small ? 18 : 22,
          color: filled ? face0 : goldText,
        ),
      );
      _text(
        Rect.fromLTWH(cell.left, c.dy + r + (small ? 3 : 8), cell.width, 16),
        tiles[i].$2,
        small ? 10.5 : 12,
        filled ? goldText : ink,
        align: TextAlign.center,
      );
    }
  }

  /// «الصلاة القادمة»: the countdown to its adhan in the star (the widget
  /// runs it: the `countdown` slot holds the adhan's time), the prayer's
  /// name large, its adhan, and on the wide one the two after it.
  void _prayer() {
    if (small) {
      _band(60);
      final star = _star(Offset(size.width / 2, 30), 23);
      _slots.add(
        WidgetSlot(
          'countdown',
          Rect.fromLTWH(star.left - 6, star.center.dy - 9, star.width + 12, 18),
          size: 12,
          min: 8,
          weight: 700,
          color: goldText,
          center: true,
        ),
      );
      _text(_at(16, 70, size.width - 32, 16), l.nextPrayerLabel, 11, goldText);
      _slots.add(
        WidgetSlot(
          'prayer',
          _at(16, 88, size.width - 32, 36),
          size: 28,
          min: 14,
          weight: 700,
          color: ink,
        ),
      );
      _slots.add(
        WidgetSlot(
          'adhan',
          _at(16, 136, size.width - 32, 20),
          size: 12,
          color: sub,
        ),
      );
      _taps['button'] = Offset.zero & size;
      return;
    }
    final p = _panel(120);
    final star = _star(p.center, 36);
    _slots.add(
      WidgetSlot(
        'countdown',
        Rect.fromLTWH(star.left - 4, star.center.dy - 14, star.width + 8, 22),
        size: 17,
        min: 10,
        weight: 700,
        color: goldText,
        center: true,
      ),
    );
    _text(
      Rect.fromLTWH(star.left, star.center.dy + 9, star.width, 14),
      l.widgetTimeLeft,
      10,
      sub,
      weight: FontWeight.w400,
      align: TextAlign.center,
    );
    _text(_at(20, 14, 200, 16), l.nextPrayerLabel, 11, goldText);
    _slots.add(
      WidgetSlot(
        'prayer',
        _at(20, 38, size.width - 160, 40),
        size: 30,
        min: 14,
        weight: 700,
        color: ink,
      ),
    );
    _slots.add(
      WidgetSlot(
        'adhan',
        _at(20, 82, size.width - 160, 20),
        size: 13,
        color: sub,
      ),
    );
    _slots.add(
      WidgetSlot(
        'rest',
        _at(20, 134, size.width - 160, 18),
        size: 12,
        color: sub,
      ),
    );
    _taps['button'] = Offset.zero & size;
  }
}
