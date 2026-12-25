import 'package:mosaic_server/src/room/room_images.dart';
import 'package:mosaic_server/src/room/room_utils.dart';
import 'package:test/test.dart';

void main() {
  group('RoomImages', () {
    test('allows only the 3 built-in picture keys', () {
      expect(RoomImages.allowedKeys, hasLength(3));
      for (final key in RoomImages.allowedKeys) {
        expect(RoomImages.isValidImageKey(key), isTrue);
      }
      expect(RoomImages.isValidImageKey('unknown_picture'), isFalse);
      expect(RoomImages.isValidImageKey(''), isFalse);
    });

    test('allows only 60, 90, and 120 second round durations', () {
      expect(RoomImages.allowedDurations, [60, 90, 120]);
      expect(RoomImages.isValidDuration(60), isTrue);
      expect(RoomImages.isValidDuration(90), isTrue);
      expect(RoomImages.isValidDuration(120), isTrue);
      expect(RoomImages.isValidDuration(30), isFalse);
      expect(RoomImages.isValidDuration(180), isFalse);
    });

    test('chooseGrid picks smallest grid for 2..17+ players', () {
      expect(RoomImages.chooseGrid(2), (rows: 2, cols: 2));
      expect(RoomImages.chooseGrid(4), (rows: 2, cols: 2));
      expect(RoomImages.chooseGrid(5), (rows: 2, cols: 3));
      expect(RoomImages.chooseGrid(6), (rows: 2, cols: 3));
      expect(RoomImages.chooseGrid(7), (rows: 3, cols: 3));
      expect(RoomImages.chooseGrid(9), (rows: 3, cols: 3));
      expect(RoomImages.chooseGrid(10), (rows: 3, cols: 4));
      expect(RoomImages.chooseGrid(12), (rows: 3, cols: 4));
      expect(RoomImages.chooseGrid(13), (rows: 4, cols: 4));
      expect(RoomImages.chooseGrid(16), (rows: 4, cols: 4));
      expect(RoomImages.chooseGrid(20), (rows: 4, cols: 4));
    });

    test('firstFreeTileIndex finds lowest gap or returns null when full', () {
      expect(
        RoomImages.firstFreeTileIndex(
          rows: 2,
          cols: 2,
          assignedIndices: [0, 1],
        ),
        2,
      );
      expect(
        RoomImages.firstFreeTileIndex(
          rows: 2,
          cols: 2,
          assignedIndices: [0, 2, 3],
        ),
        1,
      );
      expect(
        RoomImages.firstFreeTileIndex(
          rows: 2,
          cols: 2,
          assignedIndices: [0, 1, 2, 3, null],
        ),
        isNull,
      );
    });
  });

  group('RoomUtils.constantTimeEquals', () {
    test('returns true only for exact matches', () {
      expect(RoomUtils.constantTimeEquals('secret-abc', 'secret-abc'), isTrue);
      expect(RoomUtils.constantTimeEquals('secret-abc', 'secret-abd'), isFalse);
      expect(RoomUtils.constantTimeEquals('secret-abc', 'secret-ab'), isFalse);
    });
  });
}
