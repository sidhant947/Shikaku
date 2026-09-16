import 'package:shikaku/domain/models/game_level.dart';

class CellRules {
  const CellRules._();

  static bool isValidBlock(RectBlock rect, GameLevel level) {
    final numbersInside = <int>[];
    for (int r = rect.minRow; r <= rect.maxRow; r++) {
      for (int c = rect.minCol; c <= rect.maxCol; c++) {
        if (level.numbers[r][c] > 0) {
          numbersInside.add(level.numbers[r][c]);
        }
      }
    }
    return numbersInside.length == 1 && numbersInside.first == rect.area;
  }

  static bool isComplete(List<RectBlock> placedRects, GameLevel level) {
    final n = level.gridSize;
    int coveredCount = 0;
    final covered = List.generate(n, (_) => List<bool>.filled(n, false));

    for (final rect in placedRects) {
      final numbersInside = <int>[];
      for (int r = rect.minRow; r <= rect.maxRow; r++) {
        for (int c = rect.minCol; c <= rect.maxCol; c++) {
          if (covered[r][c]) return false;
          covered[r][c] = true;
          coveredCount++;
          if (level.numbers[r][c] > 0) {
            numbersInside.add(level.numbers[r][c]);
          }
        }
      }

      if (numbersInside.length != 1 || numbersInside.first != rect.area) {
        return false;
      }
    }

    return coveredCount == n * n;
  }

  static RectBlock? suggestHint(List<RectBlock> placedRects, GameLevel level) {
    for (final solRect in level.solutionRects) {
      final alreadyPlaced = placedRects.any((r) =>
          r.minRow == solRect.minRow &&
          r.maxRow == solRect.maxRow &&
          r.minCol == solRect.minCol &&
          r.maxCol == solRect.maxCol);
      if (!alreadyPlaced) {
        return solRect;
      }
    }
    return null;
  }
}
