import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shikaku/domain/models/game_level.dart';

class LevelGenerator {
  final Map<int, GameLevel> _cache = {};
  final Set<int> _generating = {};

  GameLevel generate(int levelNumber) {
    if (_cache.containsKey(levelNumber)) {
      return _cache.remove(levelNumber)!;
    }
    return _generateInternal(levelNumber);
  }

  Future<GameLevel> generateAsync(int levelNumber) async {
    if (_cache.containsKey(levelNumber)) {
      return _cache.remove(levelNumber)!;
    }
    return compute(_isolateGenerate, levelNumber);
  }

  static GameLevel _isolateGenerate(int levelNumber) {
    return LevelGenerator()._generateInternal(levelNumber);
  }

  GameLevel _generateInternal(int levelNumber) {
    final random = Random(levelNumber);
    final gridSize = _getGridSize(levelNumber);
    return _generateLevelWithSeed(levelNumber, gridSize, random);
  }

  void pregenerateAround(int currentLevel, {int range = 1}) {
    for (int i = 0; i <= range; i++) {
      final levelNumber = currentLevel + i;
      if (levelNumber < 1) continue;
      if (!_cache.containsKey(levelNumber) && !_generating.contains(levelNumber)) {
        _generating.add(levelNumber);
        compute(_isolateGenerate, levelNumber).then((level) {
          _cache[levelNumber] = level;
          _generating.remove(levelNumber);
        }).catchError((e) {
          _generating.remove(levelNumber);
        });
      }
    }
  }

  Future<GameLevel> generateRandomAsync({required int gridSize, required int seed}) {
    return compute(_isolateGenerateRandom, {'gridSize': gridSize, 'seed': seed});
  }

  static GameLevel _isolateGenerateRandom(Map<String, int> params) {
    return LevelGenerator().generateRandom(
      gridSize: params['gridSize']!,
      seed: params['seed']!,
    );
  }

  GameLevel generateRandom({required int gridSize, required int seed}) {
    final random = Random(seed);
    return _generateLevelWithSeed(-1, gridSize, random);
  }

  int _getGridSize(int level) {
    if (level <= 5) return 5;
    if (level <= 20) return 6;
    if (level <= 45) return 7;
    if (level <= 80) return 8;
    if (level <= 130) return 9;
    if (level <= 190) return 10;
    if (level <= 250) return 11;
    return 12;
  }

  GameLevel _generateLevelWithSeed(
    int levelNumber,
    int gridSize,
    Random random,
  ) {
    for (int attempt = 0; attempt < 200; attempt++) {
      final subSeed = levelNumber >= 0 ? (levelNumber * 1000 + attempt) : random.nextInt(1000000);
      final rng = Random(subSeed);
      final covered = List.generate(gridSize, (_) => List<bool>.filled(gridSize, false));
      final solutionRects = <RectBlock>[];

      bool failed = false;

      for (int r = 0; r < gridSize; r++) {
        for (int c = 0; c < gridSize; c++) {
          if (covered[r][c]) continue;

          int maxH = 0;
          while (r + maxH < gridSize && !covered[r + maxH][c]) {
            maxH++;
          }

          if (maxH == 0) {
            failed = true;
            break;
          }

          final possibleHeights = <int>[];
          for (int h = 1; h <= maxH; h++) {
            possibleHeights.add(h);
          }
          possibleHeights.shuffle(rng);

          bool rectPlaced = false;
          for (final h in possibleHeights) {
            int maxW = 0;
            while (c + maxW < gridSize) {
              bool valid = true;
              for (int i = 0; i < h; i++) {
                if (covered[r + i][c + maxW]) {
                  valid = false;
                  break;
                }
              }
              if (!valid) break;
              maxW++;
            }

            if (maxW == 0) continue;

            final possibleWidths = <int>[];
            for (int w = 1; w <= maxW; w++) {
              possibleWidths.add(w);
            }
            possibleWidths.shuffle(rng);

            for (final w in possibleWidths) {
              final area = w * h;
              if (area < 2 || area > (gridSize <= 6 ? 12 : 18)) continue;

              final rect = RectBlock(r, c, r + h - 1, c + w - 1);
              solutionRects.add(rect);
              for (int i = r; i < r + h; i++) {
                for (int j = c; j < c + w; j++) {
                  covered[i][j] = true;
                }
              }
              rectPlaced = true;
              break;
            }

            if (rectPlaced) break;
          }

          if (!rectPlaced) {
            failed = true;
            break;
          }
        }
        if (failed) break;
      }

      if (!failed && solutionRects.isNotEmpty) {
        final numbers = List.generate(gridSize, (_) => List<int>.filled(gridSize, 0));
        for (final rect in solutionRects) {
          final numR = rect.minRow + rng.nextInt(rect.height);
          final numC = rect.minCol + rng.nextInt(rect.width);
          numbers[numR][numC] = rect.area;
        }

        return GameLevel(
          levelNumber: levelNumber,
          gridSize: gridSize,
          numbers: numbers,
          solutionRects: solutionRects,
        );
      }
    }

    final solutionRects = [
      RectBlock(0, 0, gridSize - 1, (gridSize ~/ 2) - 1),
      RectBlock(0, gridSize ~/ 2, gridSize - 1, gridSize - 1),
    ];
    final numbers = List.generate(gridSize, (_) => List<int>.filled(gridSize, 0));
    numbers[0][0] = solutionRects[0].area;
    numbers[0][gridSize ~/ 2] = solutionRects[1].area;

    return GameLevel(
      levelNumber: levelNumber,
      gridSize: gridSize,
      numbers: numbers,
      solutionRects: solutionRects,
    );
  }
}
