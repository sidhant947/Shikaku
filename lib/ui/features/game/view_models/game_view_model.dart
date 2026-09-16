import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shikaku/data/repositories/progress_repository.dart';
import 'package:shikaku/data/services/settings_service.dart';
import 'package:shikaku/domain/models/game_level.dart';
import 'package:shikaku/domain/use_cases/cell_rules.dart';
import 'package:shikaku/domain/use_cases/level_generator.dart';
import 'package:shikaku/ui/core/utils/app_haptics.dart';

@immutable
class _Snapshot {
  const _Snapshot(this.placedRects, this.moveCount);
  final List<RectBlock> placedRects;
  final int moveCount;
}

@immutable
class GameViewModelState {
  const GameViewModelState({
    this.level,
    this.placedRects = const [],
    this.previewRect,
    this.isLoading = false,
    this.isComplete = false,
    this.moveCount = 0,
    this.elapsedSeconds = 0,
    this.canUndo = false,
    this.hintRect,
    this.hintsRemaining = 2,
    this.error,
    this.isRandomMode = false,
    this.randomDifficulty,
    this.randomSeed,
    this.randomGridSize,
    this.undoingRect,
  });

  final GameLevel? level;
  final List<RectBlock> placedRects;
  final RectBlock? previewRect;
  final bool isLoading;
  final bool isComplete;
  final int moveCount;
  final int elapsedSeconds;
  final bool canUndo;
  final RectBlock? hintRect;
  final int hintsRemaining;
  final String? error;
  final bool isRandomMode;
  final String? randomDifficulty;
  final int? randomSeed;
  final int? randomGridSize;
  final RectBlock? undoingRect;

  GameViewModelState copyWith({
    GameLevel? level,
    List<RectBlock>? placedRects,
    RectBlock? previewRect,
    bool clearPreview = false,
    bool? isLoading,
    bool? isComplete,
    int? moveCount,
    int? elapsedSeconds,
    bool? canUndo,
    RectBlock? hintRect,
    bool clearHint = false,
    int? hintsRemaining,
    String? error,
    bool? isRandomMode,
    String? randomDifficulty,
    int? randomSeed,
    int? randomGridSize,
    RectBlock? undoingRect,
    bool clearUndoing = false,
  }) {
    return GameViewModelState(
      level: level ?? this.level,
      placedRects: placedRects ?? this.placedRects,
      previewRect: clearPreview ? null : (previewRect ?? this.previewRect),
      isLoading: isLoading ?? this.isLoading,
      isComplete: isComplete ?? this.isComplete,
      moveCount: moveCount ?? this.moveCount,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      canUndo: canUndo ?? this.canUndo,
      hintRect: clearHint ? null : (hintRect ?? this.hintRect),
      hintsRemaining: hintsRemaining ?? this.hintsRemaining,
      error: error,
      isRandomMode: isRandomMode ?? this.isRandomMode,
      randomDifficulty: randomDifficulty ?? this.randomDifficulty,
      randomSeed: randomSeed ?? this.randomSeed,
      randomGridSize: randomGridSize ?? this.randomGridSize,
      undoingRect: clearUndoing ? null : (undoingRect ?? this.undoingRect),
    );
  }
}

class GameViewModel extends StateNotifier<GameViewModelState> {
  GameViewModel({
    required this.progressRepository,
    required this.levelGenerator,
    required this.settingsService,
  }) : super(const GameViewModelState());

  final ProgressRepository progressRepository;
  final LevelGenerator levelGenerator;
  final SettingsService settingsService;

  static const int _maxUndo = 50;
  final List<_Snapshot> _undoStack = [];
  Timer? _timer;
  Timer? _hintTimer;

  Point<int>? _dragStart;

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _stopTimer();
        return;
      }
      if (state.isComplete) {
        _timer?.cancel();
        return;
      }
      state = state.copyWith(elapsedSeconds: state.elapsedSeconds + 1);
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> loadLevel(int levelNumber) async {
    _undoStack.clear();
    state = const GameViewModelState(isLoading: true);

    try {
      final level = await levelGenerator.generateAsync(levelNumber);
      if (!mounted) return;

      final progress = await progressRepository.getProgress();
      if (!mounted) return;

      List<RectBlock> placedRects = [];
      int moveCount = 0;
      int elapsed = 0;

      if (progress.savedLevelNumber == levelNumber && progress.savedRects != null) {
        placedRects = progress.savedRects!
            .where((r) => r.length == 4)
            .map((r) => RectBlock(r[0], r[1], r[2], r[3]))
            .toList();
        moveCount = progress.savedMoveCount;
        elapsed = progress.savedElapsedSeconds;
      }

      final isComplete = CellRules.isComplete(placedRects, level);

      state = GameViewModelState(
        level: level,
        placedRects: placedRects,
        moveCount: moveCount,
        elapsedSeconds: elapsed,
        isComplete: isComplete,
        hintsRemaining: 2,
      );

      if (!isComplete) _startTimer();
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load level: $e',
      );
    }
  }

  int _parseGridSize(String difficulty) {
    final lower = difficulty.toLowerCase().trim();
    if (lower.contains('x')) {
      final parts = lower.split('x');
      final size = int.tryParse(parts[0].trim());
      if (size != null && size >= 4 && size <= 12) return size;
    }
    switch (lower) {
      case 'easy':
      case '5x5':
        return 5;
      case 'medium':
      case '6x6':
        return 6;
      case 'hard':
      case '7x7':
        return 7;
      case '8x8':
        return 8;
      case '9x9':
        return 9;
      case '10x10':
        return 10;
      case '11x11':
        return 11;
      case '12x12':
        return 12;
      default:
        return 5;
    }
  }

  Future<void> loadRandomLevel(String difficulty, {int? seed}) async {
    _undoStack.clear();
    final levelSeed = seed ?? DateTime.now().millisecondsSinceEpoch;
    final gridSize = _parseGridSize(difficulty);

    state = GameViewModelState(
      isLoading: true,
      isRandomMode: true,
      randomDifficulty: difficulty,
      randomSeed: levelSeed,
      randomGridSize: gridSize,
      hintsRemaining: 2,
    );

    try {
      final level = await levelGenerator.generateRandomAsync(
        gridSize: gridSize,
        seed: levelSeed,
      );
      if (!mounted) return;

      state = state.copyWith(
        level: level,
        placedRects: const [],
        moveCount: 0,
        elapsedSeconds: 0,
        canUndo: false,
        isLoading: false,
        randomGridSize: gridSize,
        hintsRemaining: 2,
      );
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load random level: $e',
      );
    }
  }

  void startDrag(int r, int c) {
    final level = state.level;
    if (state.isComplete || level == null) return;
    if (r < 0 || r >= level.gridSize || c < 0 || c >= level.gridSize) return;

    _dragStart = Point(r, c);
    AppHaptics.selectionClick();
    state = state.copyWith(previewRect: RectBlock(r, c, r, c));
  }

  void updateDrag(int r, int c) {
    final level = state.level;
    if (state.isComplete || level == null || _dragStart == null) return;
    final clampedR = r.clamp(0, level.gridSize - 1);
    final clampedC = c.clamp(0, level.gridSize - 1);

    final newPreview = RectBlock(_dragStart!.x, _dragStart!.y, clampedR, clampedC);
    if (state.previewRect != newPreview) {
      AppHaptics.selectionClick();
      state = state.copyWith(previewRect: newPreview);
    }
  }

  void endDrag() {
    final level = state.level;
    final preview = state.previewRect;
    _dragStart = null;
    if (state.isComplete || level == null || preview == null) {
      state = state.copyWith(clearPreview: true);
      return;
    }

    final is1x1 = preview.area == 1;
    if (is1x1) {
      final existingIdx = state.placedRects.indexWhere((rect) => rect.contains(preview.r1, preview.c1));
      if (existingIdx >= 0) {
        _pushUndo();
        final removedRect = state.placedRects[existingIdx];
        final updatedRects = List<RectBlock>.from(state.placedRects)..removeAt(existingIdx);
        AppHaptics.lightImpact();

        final isComplete = CellRules.isComplete(updatedRects, level);

        state = state.copyWith(
          placedRects: updatedRects,
          clearPreview: true,
          moveCount: state.moveCount + 1,
          isComplete: isComplete,
          canUndo: _undoStack.isNotEmpty,
          clearHint: true,
          undoingRect: removedRect,
        );
        _persistInProgress();
        _clearUndoingAfterDelay();
        return;
      } else {
        state = state.copyWith(clearPreview: true);
        return;
      }
    }

    _pushUndo();

    final updatedRects = state.placedRects.where((r) => !r.overlaps(preview)).toList();
    updatedRects.add(preview);

    AppHaptics.mediumImpact();

    final isComplete = CellRules.isComplete(updatedRects, level);

    if (isComplete) {
      AppHaptics.heavyImpact();
      AppHaptics.vibrate();
      _stopTimer();
    }

    state = state.copyWith(
      placedRects: updatedRects,
      clearPreview: true,
      moveCount: state.moveCount + 1,
      isComplete: isComplete,
      canUndo: _undoStack.isNotEmpty,
      clearHint: true,
    );

    _persistInProgress();
  }

  void _pushUndo() {
    _undoStack.add(_Snapshot(List<RectBlock>.from(state.placedRects), state.moveCount));
    if (_undoStack.length > _maxUndo) {
      _undoStack.removeAt(0);
    }
  }

  void undo() {
    if (_undoStack.isEmpty || state.level == null || state.isComplete) return;
    final snapshot = _undoStack.removeLast();
    AppHaptics.lightImpact();

    final removed = state.placedRects.where((r) => !snapshot.placedRects.contains(r)).toList();
    final undoingRect = removed.isNotEmpty ? removed.first : null;

    state = state.copyWith(
      placedRects: snapshot.placedRects,
      moveCount: snapshot.moveCount,
      canUndo: _undoStack.isNotEmpty,
      clearHint: true,
      undoingRect: undoingRect,
    );
    _clearUndoingAfterDelay();
    _persistInProgress();
  }

  void _clearUndoingAfterDelay() {
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        state = state.copyWith(clearUndoing: true);
      }
    });
  }

  void revealHint() {
    final level = state.level;
    if (level == null || state.isComplete || state.hintsRemaining <= 0) return;

    final hintRect = CellRules.suggestHint(state.placedRects, level);
    if (hintRect == null) return;

    _pushUndo();

    final updatedRects = state.placedRects.where((r) => !r.overlaps(hintRect)).toList();
    updatedRects.add(hintRect);

    final isComplete = CellRules.isComplete(updatedRects, level);

    if (isComplete) {
      AppHaptics.heavyImpact();
      AppHaptics.vibrate();
      _stopTimer();
    } else {
      AppHaptics.mediumImpact();
    }

    state = state.copyWith(
      placedRects: updatedRects,
      moveCount: state.moveCount + 1,
      isComplete: isComplete,
      canUndo: _undoStack.isNotEmpty,
      hintsRemaining: state.hintsRemaining - 1,
      hintRect: hintRect,
    );

    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) state = state.copyWith(clearHint: true);
    });

    _persistInProgress();
  }

  void _persistInProgress() {
    final level = state.level;
    if (level == null || state.isRandomMode || state.isComplete) return;
    progressRepository.saveInProgress(
      level.levelNumber,
      state.placedRects,
      state.moveCount,
      state.elapsedSeconds,
    );
  }

  Future<void> completeLevel() async {
    final level = state.level;
    if (level == null || !state.isComplete) return;
    if (state.isRandomMode) {
      await progressRepository.addRandomLevelMoves(state.moveCount);
    } else {
      await progressRepository.completeLevel(level.levelNumber, state.moveCount);
      if (!mounted) return;
      await progressRepository.recordLevelResult(
        level.levelNumber,
        state.moveCount,
        state.elapsedSeconds,
      );
      if (!mounted) return;
      await progressRepository.clearInProgress();
    }
  }

  Future<void> resetLevel() async {
    final level = state.level;
    if (level == null) return;
    if (state.isRandomMode) {
      await loadRandomLevel(state.randomDifficulty ?? '5x5', seed: state.randomSeed);
    } else {
      await progressRepository.clearInProgress();
      if (!mounted) return;
      await loadLevel(level.levelNumber);
    }
  }

  @override
  void dispose() {
    _stopTimer();
    _hintTimer?.cancel();
    super.dispose();
  }
}
