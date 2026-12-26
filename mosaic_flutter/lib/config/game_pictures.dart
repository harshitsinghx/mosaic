/// Difficulty label shown in the host picture picker.
enum PictureDifficulty {
  easy('Easy'),
  detailed('Detailed');

  final String label;
  const PictureDifficulty(this.label);
}

/// Built-in Mosaic pictures matching the server's `RoomImages.allowedKeys`.
class GamePicture {
  final String key;
  final String title;
  final String assetPath;
  final PictureDifficulty difficulty;

  const GamePicture({
    required this.key,
    required this.title,
    required this.assetPath,
    required this.difficulty,
  });

  bool get isEasy => difficulty == PictureDifficulty.easy;
}

abstract final class GamePictures {
  /// Ordered with Easy pictures first so hosts can pick quick 60s rounds fast.
  static const List<GamePicture> all = [
    GamePicture(
      key: 'big_rainbow',
      title: 'Big Rainbow',
      assetPath: 'assets/pictures/big_rainbow.png',
      difficulty: PictureDifficulty.easy,
    ),
    GamePicture(
      key: 'friendly_fish',
      title: 'Friendly Fish',
      assetPath: 'assets/pictures/friendly_fish.png',
      difficulty: PictureDifficulty.easy,
    ),
    GamePicture(
      key: 'sunset_lighthouse',
      title: 'Sunset Lighthouse',
      assetPath: 'assets/pictures/sunset_lighthouse.png',
      difficulty: PictureDifficulty.detailed,
    ),
    GamePicture(
      key: 'cozy_island',
      title: 'Cozy Island',
      assetPath: 'assets/pictures/cozy_island.png',
      difficulty: PictureDifficulty.detailed,
    ),
    GamePicture(
      key: 'space_rocket',
      title: 'Space Rocket',
      assetPath: 'assets/pictures/space_rocket.png',
      difficulty: PictureDifficulty.detailed,
    ),
  ];

  static GamePicture? byKey(String? key) {
    if (key == null) return null;
    for (final picture in all) {
      if (picture.key == key) return picture;
    }
    return null;
  }

  /// Converts a 0-based [tileIndex] into 0-based `(row, col)` coordinates for
  /// a left-to-right, top-to-bottom grid of width [cols].
  static ({int row, int col}) tileCoords({
    required int tileIndex,
    required int cols,
  }) {
    return (row: tileIndex ~/ cols, col: tileIndex % cols);
  }
}
