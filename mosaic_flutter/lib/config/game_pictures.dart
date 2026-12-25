/// Built-in Mosaic pictures matching the server's `RoomImages.allowedKeys`.
class GamePicture {
  final String key;
  final String title;
  final String assetPath;

  const GamePicture({
    required this.key,
    required this.title,
    required this.assetPath,
  });
}

abstract final class GamePictures {
  static const List<GamePicture> all = [
    GamePicture(
      key: 'sunset_lighthouse',
      title: 'Sunset Lighthouse',
      assetPath: 'assets/pictures/sunset_lighthouse.png',
    ),
    GamePicture(
      key: 'cozy_island',
      title: 'Cozy Island',
      assetPath: 'assets/pictures/cozy_island.png',
    ),
    GamePicture(
      key: 'space_rocket',
      title: 'Space Rocket',
      assetPath: 'assets/pictures/space_rocket.png',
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
