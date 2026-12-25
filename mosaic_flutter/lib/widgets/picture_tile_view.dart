// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Displays only a single cropped tile `(row, col)` from a full square image
/// sliced into a `rows x cols` grid, without showing the rest of the picture.
class PictureTileView extends StatelessWidget {
  final String assetPath;
  final int rows;
  final int cols;
  final int row;
  final int col;

  const PictureTileView({
    super.key,
    required this.assetPath,
    required this.rows,
    required this.cols,
    required this.row,
    required this.col,
  });

  @override
  Widget build(BuildContext context) {
    // Full image is square (1:1), so each tile has width:height == rows:cols.
    return AspectRatio(
      aspectRatio: rows / cols,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = constraints.maxWidth;
            final tileHeight = constraints.maxHeight;
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: -col * tileWidth,
                  top: -row * tileHeight,
                  width: tileWidth * cols,
                  height: tileHeight * rows,
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
