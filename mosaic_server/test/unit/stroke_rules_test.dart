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
    }) => StrokeInput(
      gestureId: gestureId,
      clientStrokeId: id,
      color: color,
      width: width,
      points:
          points ?? [StrokePoint(x: 0.1, y: 0.2), StrokePoint(x: 0.8, y: 0.9)],
    );

    test('accepts all 8 colours, eraser, and 3 brush widths', () {
      expect(StrokeRules.allowedColors, hasLength(8));
      expect(StrokeRules.allowedWidths, hasLength(3));

      for (final color in StrokeRules.allowedColors) {
        expect(StrokeRules.validate(validInput(color: color)), isNull);
      }
      expect(
        StrokeRules.validate(validInput(color: StrokeRules.eraserColor)),
        isNull,
      );
      for (final width in StrokeRules.allowedWidths) {
        expect(StrokeRules.validate(validInput(width: width)), isNull);
      }
    });

    test('rejects invalid gestureId, colour, width, and clientStrokeId', () {
      expect(StrokeRules.validate(validInput(gestureId: '')), isNotNull);
      expect(StrokeRules.validate(validInput(gestureId: 'g' * 65)), isNotNull);
      expect(StrokeRules.validate(validInput(gestureId: 'bad id!')), isNotNull);
      expect(StrokeRules.validate(validInput(color: '#00FF00')), isNotNull);
      expect(StrokeRules.validate(validInput(width: 0.5)), isNotNull);
      expect(StrokeRules.validate(validInput(width: double.nan)), isNotNull);
      expect(StrokeRules.validate(validInput(id: '')), isNotNull);
      expect(StrokeRules.validate(validInput(id: 'a' * 65)), isNotNull);
      expect(StrokeRules.validate(validInput(id: 'bad id!')), isNotNull);
    });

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
  });
}
