import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera/src/features/widgets/models/catalog.dart';
import 'package:tessera/src/features/widgets/models/widget_content.dart';
import 'package:tessera/src/features/widgets/models/widget_style.dart';

const _style = WidgetStyle(
  font: 'dot',
  weight: 700,
  scale: 1.2,
  tracking: 0.05,
  text: Color(0xFFE8ECF4),
  accent: Color(0x808FA8D8),
  background: Background(
    kind: BgKind.gradient,
    color: Color(0xFF16213A),
    color2: Color(0xFF22262B),
  ),
  opacity: 0.4,
  radius: 12,
  padding: 16,
  toggles: {'seconds': true, 'hours': '24'},
  elements: {
    'day': ElementStyle(
      font: 'mono',
      weight: 700,
      scale: 1.15,
      tracking: 0.04,
      color: Color(0xFFD4FF3A),
      opacity: 0.8,
    ),
  },
);

WidgetStyle _roundTrip(WidgetStyle s) => WidgetStyle.fromJson(
  jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
);

void main() {
  group('WidgetStyle v3', () {
    test('round-trips through JSON, toggles and elements included', () {
      expect(_roundTrip(_style), _style);
    });

    test('writes the schema version and unsigned ARGB for Kotlin', () {
      final json = _style.toJson();
      expect(json['v'], 3);
      expect((json['bg']! as Map)['color'], 0xFF16213A);
      expect((json['bg']! as Map)['kind'], 'gradient');
      expect(json['accent'], 0x808FA8D8);
      final day = (json['elements']! as Map)['day']! as Map;
      expect(day['font'], 'mono');
      expect(day['color'], 0xFFD4FF3A);
      expect(day['scale'], 1.15);
    });

    test('element overrides are sparse', () {
      const e = ElementStyle(weight: 600);
      expect(e.toJson(), {'weight': 600});
    });

    test('clamps element values out of range', () {
      final style = WidgetStyle.fromJson({
        ..._style.toJson(),
        'elements': {
          'day': {'scale': 99, 'tracking': -9, 'weight': 950, 'opacity': -1},
        },
      });
      final day = style.elements['day']!;
      expect(day.scale, ElementStyle.maxScale);
      expect(day.tracking, WidgetStyle.minTracking);
      expect(day.weight, ElementStyle.maxWeight);
      expect(day.opacity, 0);
    });

    test('v2 styles migrate with no element overrides', () {
      final v2 = _style.toJson()
        ..['v'] = 2
        ..remove('elements');
      final migrated = WidgetStyle.fromJson(v2);
      expect(migrated.elements, isEmpty);
      expect(migrated, _style.copyWith(elements: const {}));
    });

    test('updateElement adds an override and removes it when empty', () {
      final withDay = _style.updateElement(
        'weekday',
        (e) => e.copyWith(scale: 1.2),
      );
      expect(withDay.elements['weekday']!.scale, 1.2);
      final cleared = withDay.updateElement(
        'weekday',
        (_) => const ElementStyle(),
      );
      expect(cleared.elements.containsKey('weekday'), isFalse);
    });

    test('clamps out-of-range values', () {
      final json = _style.toJson()
        ..['opacity'] = 3
        ..['radius'] = -4
        ..['scale'] = 9
        ..['tracking'] = 1
        ..['padding'] = 0;
      final style = WidgetStyle.fromJson(json);
      expect(style.opacity, 1);
      expect(style.radius, WidgetStyle.minRadius);
      expect(style.scale, WidgetStyle.maxScale);
      expect(style.tracking, WidgetStyle.maxTracking);
      expect(style.padding, WidgetStyle.minPadding);
    });

    test('toggle order does not affect equality', () {
      final a = _style.copyWith(toggles: {'a': true, 'b': 'x'});
      final b = _style.copyWith(toggles: {'b': 'x', 'a': true});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });

  group('v0.1 migration', () {
    final v1 = {
      'background': 0xFF16213A,
      'opacity': 0.8,
      'radius': 18.0,
      'text': 0xFFE8ECF4,
      'accent': 0xFF8FA8D8,
      'scale': 1.1,
      'weight': 'medium',
    };

    test('fromJson migrates a style without a schema version', () {
      final style = WidgetStyle.fromJson(v1);
      expect(style.font, 'sans');
      expect(style.weight, 500);
      expect(style.background.kind, BgKind.solid);
      expect(style.background.color, const Color(0xFF16213A));
      expect(style.opacity, 0.8);
      expect(style.radius, 18);
      expect(style.scale, 1.1);
      expect(style.padding, 20);
      expect(style.toggles, isEmpty);
    });

    test('maps each v0.1 weight to its numeric weight', () {
      for (final (name, weight) in [
        ('light', 300),
        ('regular', 400),
        ('medium', 500),
      ]) {
        expect(WidgetStyle.fromV1({...v1, 'weight': name}).weight, weight);
      }
    });

    test('a migrated style survives a v3 round trip', () {
      final migrated = WidgetStyle.fromV1(v1);
      expect(_roundTrip(migrated), migrated);
    });
  });

  test('snapWeight picks the nearest available face', () {
    expect(snapWeight(650, [300, 400, 500, 700]), 700);
    expect(snapWeight(100, [300, 400]), 300);
    expect(snapWeight(450, [400, 500]), 400);
  });

  test('catalog parses designs, sizes and toggles', () {
    final catalog = Catalog.fromJson({
      'fonts': [
        {
          'key': 'dot',
          'label': 'Doto',
          'weights': [300, 700],
        },
      ],
      'categories': [
        {'id': 'clock', 'label': 'Clock'},
      ],
      'designs': [
        {
          'id': 'clock.matrix',
          'category': 'clock',
          'name': 'Dot Matrix',
          'blurb': 'b',
          'motion': null,
          'sizes': [
            {
              'id': 'small',
              'cols': 2,
              'rows': 2,
              'widthDp': 170,
              'heightDp': 170,
            },
          ],
          'defaults': _style.toJson(),
          'signals': ['CALENDAR', 'CONTENT'],
          'elements': [
            {'id': 'date', 'label': 'Date'},
            {'id': 'weekday', 'label': 'Day labels'},
          ],
          'toggles': [
            {
              'key': 'pulse',
              'label': 'Pulse',
              'type': 'switch',
              'default': true,
            },
            {
              'key': 'hours',
              'label': 'Hours',
              'type': 'choice',
              'default': 'system',
              'options': [
                {'value': 'system', 'label': 'System'},
                {'value': '24', 'label': '24-hour'},
              ],
            },
          ],
        },
      ],
    });
    final design = catalog.design('clock.matrix');
    expect(design.size('small').label, '2×2');
    expect(design.defaults, _style);
    expect(design.elements.map((e) => e.id), ['date', 'weekday']);
    expect(design.elements.last.label, 'Day labels');
    expect(design.signals, {'CALENDAR', 'CONTENT'});
    expect(design.toggles.first, isA<SwitchToggle>());
    expect((design.toggles.last as ChoiceToggle).options.keys, [
      'system',
      '24',
    ]);
  });

  group('WidgetContent', () {
    test('round-trips with city and date', () {
      final content = WidgetContent(
        note: 'Hi',
        noteAuthor: '',
        countdownTitle: 'Trip',
        countdownDate: DateTime(2027, 3, 14),
        city: const City(
          name: 'Lahore',
          region: 'Punjab, Pakistan',
          latitude: 31.5,
          longitude: 74.3,
        ),
      );
      final decoded = WidgetContent.fromJson(
        jsonDecode(jsonEncode(content.toJson())) as Map<String, dynamic>,
      );
      expect(decoded.countdownDate, DateTime(2027, 3, 14));
      expect(decoded.city!.name, 'Lahore');
    });
  });
}
