import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui/ui.dart';

import 'helpers.dart';

const _periods = [
  AntTab(value: 0, label: 'Daily'),
  AntTab(value: 1, label: 'Weekly'),
  AntTab(value: 2, label: 'Monthly'),
  AntTab(value: 3, label: 'Quarterly'),
  AntTab(value: 4, label: 'Yearly'),
];

const _iconTabs = [
  AntTab(value: 0, label: 'Daily', icon: Icons.today),
  AntTab(value: 1, label: 'Weekly', icon: Icons.view_week),
  AntTab(value: 2, label: 'Monthly', icon: Icons.calendar_month),
  AntTab(value: 3, label: 'Quarterly', icon: Icons.date_range),
];

const _lockedLabel = 'Locked · facts changed since lock';
const _veryLong =
    'Locked · facts changed since lock · recompute pending · 3 sources stale';

/// Hosts [child] under a loose max-width of [width] (as in a toolbar).
Widget _boxed(double width, Widget child) => host(
  SizedBox(
    width: width,
    child: Align(alignment: Alignment.centerLeft, child: child),
  ),
);

AntTabs<int> _tabs({
  ValueChanged<int>? onChanged,
  List<AntTab<int>> tabs = _periods,
}) => AntTabs<int>(value: 1, onChanged: onChanged ?? (_) {}, tabs: tabs);

/// The RenderParagraph of the Text showing [label].
RenderParagraph _para(WidgetTester tester, String label) =>
    tester.renderObject<RenderParagraph>(find.text(label));

/// The one-line, unconstrained width of [label] in [tester]'s Text style.
double _naturalTextWidth(WidgetTester tester, String label) {
  final text = tester.widget<Text>(find.text(label));
  final painter = TextPainter(
    text: TextSpan(text: label, style: text.style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

Finder _segmentFinder() => find.descendant(
  of: find.byType(AntTabs<int>),
  matching: find.byType(AnimatedContainer),
);

/// Tab segments (one AnimatedContainer per tab), in order.
List<Rect> _segments(WidgetTester tester) => [
  for (final e in _segmentFinder().evaluate())
    tester.getRect(find.byWidget(e.widget)),
];

/// Horizontal padding of each tab segment, in order.
List<EdgeInsetsGeometry?> _paddings(WidgetTester tester) => [
  for (final e in _segmentFinder().evaluate())
    (e.widget as AnimatedContainer).padding,
];

void main() {
  final t = AntTokens.dark();

  group('AntTabs narrow widths', () {
    for (final width in [344.0, 200.0]) {
      testWidgets('fits in ${width}px without overflow', (tester) async {
        await tester.pumpWidget(_boxed(width, _tabs()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final tab in _periods) {
          final text = tester.widget<Text>(find.text(tab.label));
          expect(text.maxLines, 1, reason: tab.label);
          expect(text.overflow, TextOverflow.ellipsis, reason: tab.label);
        }
      });
    }

    testWidgets('at 200px every label ellipsizes', (tester) async {
      await tester.pumpWidget(_boxed(200, _tabs()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final tab in _periods) {
        expect(
          _para(tester, tab.label).didExceedMaxLines,
          isTrue,
          reason: tab.label,
        );
      }
    });
  });

  group('AntTabs ample width', () {
    testWidgets('shrink-wraps: each tab is label + padding, not stretched', (
      tester,
    ) async {
      await tester.pumpWidget(_boxed(780, _tabs()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final segs = _segments(tester);
      expect(segs, hasLength(_periods.length));
      var sum = 0.0;
      for (var i = 0; i < _periods.length; i++) {
        final label = _periods[i].label;
        expect(_para(tester, label).didExceedMaxLines, isFalse, reason: label);
        // Horizontal padding plus the (transparent when unselected) hairline border.
        final expected =
            _naturalTextWidth(tester, label) +
            2 * (t.space.lg + t.stroke.hairline);
        expect(segs[i].width, closeTo(expected, 0.5), reason: label);
        sum += segs[i].width;
      }
      // Different label lengths give different tab widths (no equal sharing).
      expect(segs[0].width, lessThan(segs[3].width)); // Daily < Quarterly

      // Track = segments + inset + hairline border on each side.
      expect(
        tester.getSize(find.byType(AntTabs<int>)).width,
        closeTo(sum + 2 * (t.space.xxs + t.stroke.hairline), 0.5),
      );
    });

    testWidgets('segments fill the track height', (tester) async {
      await tester.pumpWidget(_boxed(780, _tabs()));
      await tester.pumpAndSettle();
      final outer = tester.getSize(find.byType(AntTabs<int>)).height;
      final innerH = outer - 2 * (t.space.xxs + t.stroke.hairline);
      for (final seg in _segments(tester)) {
        expect(seg.height, closeTo(innerH, 0.01));
      }
      // Label is vertically centred in the selected segment.
      final sel = _segments(tester)[1];
      final label = tester.getRect(find.text('Weekly'));
      expect(label.center.dy, closeTo(sel.center.dy, 0.5));
    });
  });

  group('AntTabs without icons: padding', () {
    // Roomy threshold without an icon: 2 * (lg + hairline) + xxxl per segment.
    for (final (width, cramped) in [
      (200.0, true),
      (344.0, false),
      (780.0, false),
    ]) {
      testWidgets('5 tabs at ${width}px use ${cramped ? 'xs' : 'lg'} padding', (
        tester,
      ) async {
        await tester.pumpWidget(_boxed(width, _tabs()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final pad = cramped ? t.space.xs : t.space.lg;
        final paddings = _paddings(tester);
        expect(paddings, hasLength(_periods.length));
        for (final p in paddings) {
          expect(p, EdgeInsets.symmetric(horizontal: pad));
        }
      });
    }
  });

  group('AntTabs with icons', () {
    Finder icons() => find.descendant(
      of: find.byType(AntTabs<int>),
      matching: find.byType(Icon),
    );

    testWidgets('ample width: icons shown, lg padding, width = content', (
      tester,
    ) async {
      await tester.pumpWidget(_boxed(780, _tabs(tabs: _iconTabs)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final tab in _iconTabs) {
        expect(find.byIcon(tab.icon!), findsOneWidget, reason: tab.label);
        expect(_para(tester, tab.label).didExceedMaxLines, isFalse);
      }
      for (final p in _paddings(tester)) {
        expect(p, EdgeInsets.symmetric(horizontal: t.space.lg));
      }
      final segs = _segments(tester);
      for (var i = 0; i < _iconTabs.length; i++) {
        final label = _iconTabs[i].label;
        final expected =
            _naturalTextWidth(tester, label) +
            t.icon.sm +
            t.space.sm +
            2 * (t.space.lg + t.stroke.hairline);
        expect(segs[i].width, closeTo(expected, 0.5), reason: label);
      }
    });

    testWidgets('150px: no overflow, icons dropped, xs padding, ellipsis', (
      tester,
    ) async {
      await tester.pumpWidget(_boxed(150, _tabs(tabs: _iconTabs)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(icons(), findsNothing);
      for (final p in _paddings(tester)) {
        expect(p, EdgeInsets.symmetric(horizontal: t.space.xs));
      }
      for (final tab in _iconTabs) {
        expect(
          _para(tester, tab.label).didExceedMaxLines,
          isTrue,
          reason: tab.label,
        );
      }
    });
  });

  testWidgets('tapping a truncated tab at 200px calls onChanged', (
    tester,
  ) async {
    final got = <int>[];
    await tester.pumpWidget(_boxed(200, _tabs(onChanged: got.add)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quarterly'));
    await tester.tap(find.text('Daily'));
    await tester.pump();
    expect(got, [3, 0]);
  });

  group('AntChip', () {
    for (final width in [194.0, 120.0, 60.0]) {
      testWidgets('long label in ${width}px ellipsizes, no overflow', (
        tester,
      ) async {
        await tester.pumpWidget(
          _boxed(
            width,
            const AntChip(
              label: _lockedLabel,
              tone: AntTone.warn,
              icon: Icons.lock,
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final text = tester.widget<Text>(find.text(_lockedLabel));
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
        expect(_para(tester, _lockedLabel).didExceedMaxLines, isTrue);
      });
    }

    testWidgets('ample width: long label caps at chipMaxWidth and ellipsizes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _boxed(
          780,
          const AntChip(label: _veryLong, tone: AntTone.warn, icon: Icons.lock),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(AntChip)).width,
        t.density.chipMaxWidth,
      );
      expect(_para(tester, _veryLong).didExceedMaxLines, isTrue);
    });

    testWidgets('ample width: short label shrinks the chip to content', (
      tester,
    ) async {
      await tester.pumpWidget(_boxed(780, const AntChip(label: 'Synced')));
      expect(tester.takeException(), isNull);
      expect(_para(tester, 'Synced').didExceedMaxLines, isFalse);
      expect(
        tester.getSize(find.byType(AntChip)).width,
        closeTo(
          _naturalTextWidth(tester, 'Synced') +
              2 * (t.space.md + t.stroke.hairline),
          0.5,
        ),
      );
    });

    testWidgets('in an unbounded Row next to an Expanded: capped, sibling '
        'keeps the rest', (tester) async {
      await tester.pumpWidget(
        host(
          SizedBox(
            width: 600,
            child: Row(
              children: [
                const Expanded(child: Text('$_veryLong (sibling)')),
                const AntChip(label: _veryLong),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final chipW = tester.getSize(find.byType(AntChip)).width;
      expect(chipW, t.density.chipMaxWidth);
      expect(_para(tester, _veryLong).didExceedMaxLines, isTrue);
      expect(
        tester.getSize(find.byType(Expanded)).width,
        closeTo(600 - t.density.chipMaxWidth, 0.01),
      );
    });
  });
}
