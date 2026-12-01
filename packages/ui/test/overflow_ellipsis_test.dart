import 'package:flutter/material.dart';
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

const _lockedLabel = 'Locked · facts changed since lock';

/// Hosts [child] under a loose max-width of [width] (as in a toolbar).
Widget _boxed(double width, Widget child) => host(
  SizedBox(
    width: width,
    child: Align(alignment: Alignment.centerLeft, child: child),
  ),
);

AntTabs<int> _tabs({ValueChanged<int>? onChanged, int value = 1}) =>
    AntTabs<int>(value: value, onChanged: onChanged ?? (_) {}, tabs: _periods);

/// The RenderParagraph of the Text showing [label].
RenderParagraph _para(WidgetTester tester, String label) =>
    tester.renderObject<RenderParagraph>(find.text(label));

/// The one-line, unconstrained width of [label] laid out in [tester]'s Text.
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

/// Tab segments (one AnimatedContainer per tab), in order.
List<Rect> _segments(WidgetTester tester) => find
    .descendant(
      of: find.byType(AntTabs<int>),
      matching: find.byType(AnimatedContainer),
    )
    .evaluate()
    .map((e) => tester.getRect(find.byWidget(e.widget)))
    .toList();

void main() {
  group('AntTabs narrow widths', () {
    for (final width in [344.0, 200.0]) {
      testWidgets('fits in ${width}px without overflow', (tester) async {
        await tester.pumpWidget(_boxed(width, _tabs()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(AntTabs<int>)).width,
          lessThanOrEqualTo(width),
        );
        for (final tab in _periods) {
          final text = tester.widget<Text>(find.text(tab.label));
          expect(text.maxLines, 1, reason: tab.label);
          expect(text.overflow, TextOverflow.ellipsis, reason: tab.label);
        }
      });
    }

    testWidgets('at 200px at least one label ellipsizes', (tester) async {
      await tester.pumpWidget(_boxed(200, _tabs()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final truncated = _periods.where(
        (tab) => _para(tester, tab.label).didExceedMaxLines,
      );
      expect(truncated, isNotEmpty);
    });

    testWidgets('fits in a tight 344px box too', (tester) async {
      await tester.pumpWidget(host(SizedBox(width: 344, child: _tabs())));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('AntTabs ample width', () {
    testWidgets('shrink-wraps: each tab is label + padding, not stretched', (
      tester,
    ) async {
      await tester.pumpWidget(_boxed(780, _tabs()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final t = AntTokens.dark();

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

      final total = tester.getSize(find.byType(AntTabs<int>)).width;
      // Track = segments + inset + hairline border on each side.
      expect(total, closeTo(sum + 2 * (t.space.xxs + t.stroke.hairline), 0.5));
      expect(total, lessThan(780 * 0.8));
    });

    testWidgets('segments fill the track height', (tester) async {
      await tester.pumpWidget(_boxed(780, _tabs()));
      await tester.pumpAndSettle();
      final t = AntTokens.dark();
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

  group('AntTabs taps', () {
    testWidgets('tapping a tab calls onChanged with its value', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_boxed(780, _tabs(onChanged: got.add)));
      await tester.tap(find.text('Quarterly'));
      await tester.tap(find.text('Daily'));
      await tester.pump();
      expect(got, [3, 0]);
    });

    testWidgets('tapping a truncated tab at 200px still works', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(_boxed(200, _tabs(onChanged: got.add)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quarterly'));
      await tester.pump();
      expect(got, [3]);
    });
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
        expect(
          tester.getSize(find.byType(AntChip)).width,
          lessThanOrEqualTo(width),
        );
      });
    }

    testWidgets('ample width: shrinks to content, label not truncated', (
      tester,
    ) async {
      await tester.pumpWidget(
        _boxed(
          780,
          const AntChip(
            label: _lockedLabel,
            tone: AntTone.warn,
            icon: Icons.lock,
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final t = AntTokens.dark();
      expect(_para(tester, _lockedLabel).didExceedMaxLines, isFalse);
      final expected =
          _naturalTextWidth(tester, _lockedLabel) +
          t.icon.xs +
          t.space.xs +
          2 * (t.space.md + t.stroke.hairline);
      final w = tester.getSize(find.byType(AntChip)).width;
      expect(w, closeTo(expected, 0.5));
      expect(w, lessThan(780 * 0.6));
    });

    testWidgets('ample width: short label is not stretched', (tester) async {
      await tester.pumpWidget(_boxed(780, const AntChip(label: 'Synced')));
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.text('Synced')).width,
        closeTo(_naturalTextWidth(tester, 'Synced'), 0.5),
      );
    });
  });
}
