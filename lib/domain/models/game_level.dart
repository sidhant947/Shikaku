import 'package:material_ui/material_ui.dart';

@immutable
class RectBlock {
  const RectBlock(this.r1, this.c1, this.r2, this.c2);

  final int r1, c1, r2, c2;

  int get minRow => r1 < r2 ? r1 : r2;
  int get maxRow => r1 > r2 ? r1 : r2;
  int get minCol => c1 < c2 ? c1 : c2;
  int get maxCol => c1 > c2 ? c1 : c2;

  int get width => maxCol - minCol + 1;
  int get height => maxRow - minRow + 1;
  int get area => width * height;

  bool contains(int r, int c) => r >= minRow && r <= maxRow && c >= minCol && c <= maxCol;

  bool overlaps(RectBlock other) {
    return !(maxRow < other.minRow ||
        minRow > other.maxRow ||
        maxCol < other.minCol ||
        minCol > other.maxCol);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RectBlock &&
          minRow == other.minRow &&
          maxRow == other.maxRow &&
          minCol == other.minCol &&
          maxCol == other.maxCol;

  @override
  int get hashCode => Object.hash(minRow, maxRow, minCol, maxCol);
}

@immutable
class GameLevel {
  const GameLevel({
    required this.levelNumber,
    required this.gridSize,
    required this.numbers,
    required this.solutionRects,
  });

  final int levelNumber;
  final int gridSize;
  final List<List<int>> numbers;
  final List<RectBlock> solutionRects;
}
