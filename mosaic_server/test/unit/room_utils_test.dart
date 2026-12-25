import 'package:mosaic_server/src/room/room_utils.dart';
import 'package:serverpod/serverpod.dart';
import 'package:test/test.dart';

void main() {
  group('RoomUtils', () {
    test('generateJoinCode produces valid 6-char unambiguous codes', () {
      final codes = List.generate(100, (_) => RoomUtils.generateJoinCode());
      for (final code in codes) {
        expect(RoomUtils.isValidJoinCode(code), isTrue);
        expect(code.length, RoomUtils.joinCodeLength);
        expect(code, isNot(contains(RegExp(r'[0O1I]'))));
      }
      expect(codes.toSet().length, greaterThan(95));
    });

    test('generateToken produces unique URL-safe high-entropy tokens', () {
      final tokens = List.generate(50, (_) => RoomUtils.generateToken());
      expect(tokens.toSet().length, tokens.length);
      for (final token in tokens) {
        expect(token.length, greaterThanOrEqualTo(40));
      }
    });

    test('normalizeJoinCode and isValidJoinCode validate strictly', () {
      expect(RoomUtils.normalizeJoinCode('  ab23cd '), 'AB23CD');
      expect(RoomUtils.isValidJoinCode('AB23CD'), isTrue);
      expect(RoomUtils.isValidJoinCode('AB01CD'), isFalse);
      expect(RoomUtils.isValidJoinCode('ABCDE'), isFalse);
      expect(RoomUtils.isValidJoinCode('ABCDEFG'), isFalse);
    });

    test('normalizeNickname and isValidNickname enforce bounds', () {
      expect(RoomUtils.normalizeNickname('  Maya  '), 'Maya');
      expect(RoomUtils.isValidNickname('Maya'), isTrue);
      expect(RoomUtils.isValidNickname(''), isFalse);
      expect(
        RoomUtils.isValidNickname('A' * RoomUtils.maxNicknameLength),
        isTrue,
      );
      expect(
        RoomUtils.isValidNickname('A' * (RoomUtils.maxNicknameLength + 1)),
        isFalse,
      );
      expect(RoomUtils.isValidNickname('Maya\nHi'), isFalse);
    });

    test('resolveJoinBaseUrl omits default ports and handles null config', () {
      final httpsConfig = ServerConfig(
        port: 8082,
        publicHost: 'mosaic.example.com',
        publicPort: 443,
        publicScheme: 'https',
      );
      expect(
        RoomUtils.resolveJoinBaseUrl(httpsConfig),
        'https://mosaic.example.com',
      );

      final localConfig = ServerConfig(
        port: 8082,
        publicHost: 'localhost',
        publicPort: 8082,
        publicScheme: 'http',
      );
      expect(
        RoomUtils.resolveJoinBaseUrl(localConfig),
        'http://localhost:8082',
      );
      expect(RoomUtils.resolveJoinBaseUrl(null), 'http://localhost:8082');
    });
  });
}
