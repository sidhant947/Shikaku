import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:shikaku/domain/models/game_level.dart';

@immutable
class UserProgress {
  const UserProgress({
    this.currentLevel = 1,
    this.highestLevelCompleted = 0,
    this.totalMoves = 0,
    this.bestMoves = const {},
    this.bestTimeSeconds = const {},
    this.savedLevelNumber,
    this.savedRects,
    this.savedMoveCount = 0,
    this.savedElapsedSeconds = 0,
  });

  final int currentLevel;
  final int highestLevelCompleted;
  final int totalMoves;
  final Map<int, int> bestMoves;
  final Map<int, int> bestTimeSeconds;
  final int? savedLevelNumber;
  final List<List<int>>? savedRects;
  final int savedMoveCount;
  final int savedElapsedSeconds;

  UserProgress copyWith({
    int? currentLevel,
    int? highestLevelCompleted,
    int? totalMoves,
    Map<int, int>? bestMoves,
    Map<int, int>? bestTimeSeconds,
    int? savedLevelNumber,
    List<List<int>>? savedRects,
    int? savedMoveCount,
    int? savedElapsedSeconds,
  }) {
    return UserProgress(
      currentLevel: currentLevel ?? this.currentLevel,
      highestLevelCompleted:
          highestLevelCompleted ?? this.highestLevelCompleted,
      totalMoves: totalMoves ?? this.totalMoves,
      bestMoves: bestMoves ?? this.bestMoves,
      bestTimeSeconds: bestTimeSeconds ?? this.bestTimeSeconds,
      savedLevelNumber: savedLevelNumber ?? this.savedLevelNumber,
      savedRects: savedRects ?? this.savedRects,
      savedMoveCount: savedMoveCount ?? this.savedMoveCount,
      savedElapsedSeconds: savedElapsedSeconds ?? this.savedElapsedSeconds,
    );
  }

  UserProgress incrementLevel() {
    return copyWith(
      currentLevel: currentLevel + 1,
      highestLevelCompleted: math.max(highestLevelCompleted, currentLevel),
    );
  }

  UserProgress addMoves(int moves) {
    return copyWith(totalMoves: totalMoves + moves);
  }

  UserProgress recordLevelResult(int level, int moves, int seconds) {
    final newBestMoves = Map<int, int>.from(bestMoves);
    final newBestTime = Map<int, int>.from(bestTimeSeconds);

    final priorMoves = newBestMoves[level];
    if (priorMoves == null || moves < priorMoves) {
      newBestMoves[level] = moves;
    }
    final priorTime = newBestTime[level];
    if (priorTime == null || seconds < priorTime) {
      newBestTime[level] = seconds;
    }

    return copyWith(bestMoves: newBestMoves, bestTimeSeconds: newBestTime);
  }

  UserProgress withSavedGame({
    required int levelNumber,
    required List<RectBlock> placedRects,
    required int moveCount,
    required int elapsedSeconds,
  }) {
    return copyWith(
      savedLevelNumber: levelNumber,
      savedRects: placedRects.map((r) => [r.r1, r.c1, r.r2, r.c2]).toList(),
      savedMoveCount: moveCount,
      savedElapsedSeconds: elapsedSeconds,
    );
  }

  UserProgress withoutSavedGame() {
    return UserProgress(
      currentLevel: currentLevel,
      highestLevelCompleted: highestLevelCompleted,
      totalMoves: totalMoves,
      bestMoves: bestMoves,
      bestTimeSeconds: bestTimeSeconds,
      savedLevelNumber: null,
      savedRects: null,
      savedMoveCount: 0,
      savedElapsedSeconds: 0,
    );
  }
}
