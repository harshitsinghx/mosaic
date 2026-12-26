import 'package:mosaic_server/src/generated/protocol.dart';
import 'package:mosaic_server/src/room/stroke_rules.dart';
import 'package:test/test.dart';

void main() {
  group('StrokeRules', () {
    StrokeInput validInput({
      String gestureId = 'g-1',
      String id = 'g-1_0',
      String color = '#E85A46',
      double width = 0.026,
      List<StrokePoint>? points,
      String? fillData,
    }) => StrokeInput(
      gestureId: gestureId,
      clientStrokeId: id,
      color: color,
      width: width,
      points:
          points ?? [StrokePoint(x: 0.1, y: 0.2), StrokePoint(x: 0.8, y: 0.9)],
      fillData: fillData,
    );

    test('accepts presets, any opaque #RRGGBB, eraser, and 3 brush widths', () {
      expect(StrokeRules.allowedColors, hasLength(8));
      expect(StrokeRules.allowedWidths, hasLength(3));

      for (final color in StrokeRules.allowedColors) {
        expect(StrokeRules.validate(validInput(color: color)), isNull);
      }
      expect(StrokeRules.validate(validInput(color: '#3a7f9b')), isNull);
      expect(StrokeRules.validate(validInput(color: '#FFFFFF')), isNull);
      expect(StrokeRules.validate(validInput(color: '#000000')), isNull);
      expect(
        StrokeRules.validate(validInput(color: StrokeRules.eraserColor)),
        isNull,
      );
      expect(StrokeRules.normalizeColor('  ERASER  '), 'eraser');
      expect(StrokeRules.normalizeColor('  #3a7f9b '), '#3A7F9B');
      for (final width in StrokeRules.allowedWidths) {
        expect(StrokeRules.validate(validInput(width: width)), isNull);
      }
    });

    test(
      'rejects invalid colour formats, gestureId, width, and clientStrokeId',
      () {
        // Shorthand, alpha, missing #, named, non-hex, and empty colours.
        expect(StrokeRules.validate(validInput(color: '#F00')), isNotNull);
        expect(StrokeRules.validate(validInput(color: '#E85A4680')), isNotNull);
        expect(StrokeRules.validate(validInput(color: 'E85A46')), isNotNull);
        expect(StrokeRules.validate(validInput(color: 'red')), isNotNull);
        expect(StrokeRules.validate(validInput(color: '#ZZZZZZ')), isNotNull);
        expect(StrokeRules.validate(validInput(color: '')), isNotNull);

        expect(StrokeRules.validate(validInput(gestureId: '')), isNotNull);
        expect(
          StrokeRules.validate(validInput(gestureId: 'g' * 65)),
          isNotNull,
        );
        expect(
          StrokeRules.validate(validInput(gestureId: 'bad id!')),
          isNotNull,
        );
        expect(StrokeRules.validate(validInput(width: 0.5)), isNotNull);
        expect(StrokeRules.validate(validInput(width: double.nan)), isNotNull);
        expect(StrokeRules.validate(validInput(id: '')), isNotNull);
        expect(StrokeRules.validate(validInput(id: 'a' * 65)), isNotNull);
        expect(StrokeRules.validate(validInput(id: 'bad id!')), isNotNull);
      },
    );

    test('rejects empty, oversized, non-finite, and out-of-range points', () {
      expect(StrokeRules.validate(validInput(points: [])), isNotNull);
      expect(
        StrokeRules.validate(
          validInput(
            points: List.generate(
              StrokeRules.maxPointsPerStroke + 1,
              (i) => StrokePoint(x: 0.5, y: 0.5),
            ),
          ),
        ),
        isNotNull,
      );
      expect(
        StrokeRules.validate(
          validInput(points: [StrokePoint(x: -0.01, y: 0.5)]),
        ),
        isNotNull,
      );
      expect(
        StrokeRules.validate(
          validInput(points: [StrokePoint(x: 0.5, y: 1.01)]),
        ),
        isNotNull,
      );
      expect(
        StrokeRules.validate(
          validInput(points: [StrokePoint(x: double.infinity, y: 0.5)]),
        ),
        isNotNull,
      );
      expect(
        StrokeRules.validate(
          validInput(points: [StrokePoint(x: double.nan, y: 0.5)]),
        ),
        isNotNull,
      );
    });

    test('validates compact row-span fillData strictly', () {
      // Valid fill with single seed point & opaque #RRGGBB.
      expect(
        StrokeRules.validate(
          validInput(
            color: '#2563EB',
            points: [StrokePoint(x: 0.5, y: 0.5)],
            fillData: '128:10,20,40;11,18,42',
          ),
        ),
        isNull,
      );

      // Eraser cannot be used as a fill colour.
      expect(
        StrokeRules.validate(
          validInput(
            color: StrokeRules.eraserColor,
            points: [StrokePoint(x: 0.5, y: 0.5)],
            fillData: '128:10,20,40',
          ),
        ),
        isNotNull,
      );

      // Fill must contain exactly 1 seed point.
      expect(
        StrokeRules.validate(
          validInput(
            color: '#2563EB',
            points: [StrokePoint(x: 0.1, y: 0.1), StrokePoint(x: 0.2, y: 0.2)],
            fillData: '128:10,20,40',
          ),
        ),
        isNotNull,
      );

      // Reject wrong grid size, bad syntax, negative/out-of-range, xStart>xEnd, oversized.
      for (final bad in [
        '',
        '64:1,2,3',
        '128:',
        '128:10,20',
        '128:10,20,30,40',
        '128:-1,2,3',
        '128:128,2,3',
        '128:10,50,20',
        '128:10,20,128',
        '128:10,20,30.5',
        '128:${List.filled(StrokeRules.maxFillSpans + 1, '0,0,1').join(';')}',
        '128:${'0,0,1;' * 6000}',
      ]) {
        expect(
          StrokeRules.validate(
            validInput(
              color: '#2563EB',
              points: [StrokePoint(x: 0.5, y: 0.5)],
              fillData: bad,
            ),
          ),
          isNotNull,
          reason: 'Expected fillData "$bad" to be rejected',
        );
      }
    });
  });
}
