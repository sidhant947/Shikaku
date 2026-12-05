import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:shikaku/domain/models/game_level.dart';
import 'package:shikaku/domain/use_cases/cell_rules.dart';
import 'package:shikaku/ui/core/theme/app_colors.dart';
import 'package:shikaku/ui/core/utils/app_haptics.dart';
import 'package:shikaku/ui/core/widgets/tangible_button.dart';
import 'package:shikaku/ui/features/game/view_models/game_view_model.dart';
import 'package:shikaku/ui/providers.dart';

class _BlockTheme {
  final Color bg;
  final Color textColor;
  final Color shadowColor;
  const _BlockTheme(this.bg, this.textColor, this.shadowColor);
}

const List<_BlockTheme> _blockThemes = [
  _BlockTheme(Color(0xFFF7D547), Color(0xFF594300), Color(0xFFD8B324)),
  _BlockTheme(Color(0xFF5F72E4), Color(0xFF16236B), Color(0xFF3F51C4)),
  _BlockTheme(Color(0xFFFF5953), Color(0xFF6B0F0C), Color(0xFFD63C36)),
  _BlockTheme(Color(0xFFBDB2FA), Color(0xFF3B277E), Color(0xFF998BE0)),
  _BlockTheme(Color(0xFF98E674), Color(0xFF26540F), Color(0xFF75C24F)),
  _BlockTheme(Color(0xFFFF9D54), Color(0xFF662900), Color(0xFFD67932)),
  _BlockTheme(Color(0xFF52E3D0), Color(0xFF0C544B), Color(0xFF32C0AE)),
  _BlockTheme(Color(0xFFFF7FB2), Color(0xFF6B0C39), Color(0xFFD9578A)),
];

class GameView extends ConsumerStatefulWidget {
  const GameView({
    super.key,
    required this.levelNumber,
    this.isRandom = false,
    this.randomDifficulty = 'Easy',
  });

  final int levelNumber;
  final bool isRandom;
  final String randomDifficulty;

  @override
  ConsumerState<GameView> createState() => _GameViewState();
}

class _GameViewState extends ConsumerState<GameView> {
  Offset? _dragPosition;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      if (widget.isRandom) {
        ref.read(gameViewModelProvider.notifier).loadRandomLevel(widget.randomDifficulty);
      } else {
        ref.read(gameViewModelProvider.notifier).loadLevel(widget.levelNumber);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final state = ref.watch(gameViewModelProvider);
    AppColors.currentTheme = settings.theme;
    AppHaptics.isEnabled = settings.isHapticsEnabled;

    ref.listen<GameViewModelState>(gameViewModelProvider, (prev, next) {
      if (next.isComplete && !(prev?.isComplete ?? false)) {
        _onLevelComplete(next);
      }
    });

    return PopScope(
      canPop: state.isComplete || state.error != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _circleButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        iconSize: 18,
                        onTap: () => Navigator.maybePop(context),
                      ),
                      Text(
                        state.isRandomMode
                            ? '${state.level?.gridSize ?? state.randomGridSize ?? 5}x${state.level?.gridSize ?? state.randomGridSize ?? 5}'
                            : 'Level ${widget.levelNumber}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.headingDark,
                        ),
                      ),
                      _circleButton(
                        icon: Icons.refresh_rounded,
                        iconSize: 20,
                        onTap: () => ref.read(gameViewModelProvider.notifier).resetLevel(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: state.isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : state.error != null
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    state.error!,
                                    style: const TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  ElevatedButton(
                                    onPressed: () =>
                                        ref.read(gameViewModelProvider.notifier).resetLevel(),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            )
                          : _buildGame(state),
                ),
              ],
            ),
            ConfettiExplosion(trigger: state.isComplete),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildGame(GameViewModelState state) {
    final level = state.level;
    if (level == null) return const SizedBox.shrink();

    final N = level.gridSize;
    final isDark = AppColors.currentTheme.isDark;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _stat('Moves', '${state.moveCount}', Icons.trending_up_rounded),
              _verticalDivider(),
              _stat('Time', _formatTime(state.elapsedSeconds), Icons.timer_outlined),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: AspectRatio(
                aspectRatio: 1.0,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final sideLength = math.min(constraints.maxWidth, constraints.maxHeight);
                    final cellSize = sideLength / N;

                    return GestureDetector(
                      onPanStart: (details) {
                        setState(() => _dragPosition = details.localPosition);
                        final pos = details.localPosition;
                        final c = (pos.dx / cellSize).floor();
                        final r = (pos.dy / cellSize).floor();
                        ref.read(gameViewModelProvider.notifier).startDrag(r, c);
                      },
                      onPanUpdate: (details) {
                        setState(() => _dragPosition = details.localPosition);
                        final pos = details.localPosition;
                        final c = (pos.dx / cellSize).floor();
                        final r = (pos.dy / cellSize).floor();
                        ref.read(gameViewModelProvider.notifier).updateDrag(r, c);
                      },
                      onPanEnd: (_) {
                        setState(() => _dragPosition = null);
                        ref.read(gameViewModelProvider.notifier).endDrag();
                      },
                      onPanCancel: () {
                        setState(() => _dragPosition = null);
                        ref.read(gameViewModelProvider.notifier).endDrag();
                      },
                      child: SizedBox(
                        width: sideLength,
                        height: sideLength,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Base Grid Background (Tangible Unfilled Cells)
                            Column(
                              children: List.generate(N, (r) {
                                return Expanded(
                                  child: Row(
                                    children: List.generate(N, (c) {
                                      return Expanded(
                                        child: Container(
                                          margin: const EdgeInsets.all(2.0),
                                          decoration: BoxDecoration(
                                            color: isDark ? AppColors.surface : Colors.white,
                                            borderRadius: BorderRadius.circular(8),
                                            border: isDark ? Border.all(color: AppColors.gridLines, width: 1.0) : null,
                                            boxShadow: [
                                              BoxShadow(
                                                color: isDark ? const Color(0xFF0A0A0A) : const Color(0xFFE4E2DC),
                                                offset: const Offset(0, 3),
                                                blurRadius: 0,
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                );
                              }),
                            ),

                            // Placed Rectangles Overlay (Tangible 3D Clean Blocks)
                            ...List.generate(state.placedRects.length, (idx) {
                              final rect = state.placedRects[idx];
                              final isHinted = state.hintRect == rect;
                              final isValidMatch = CellRules.isValidBlock(rect, level);
                              final blockTheme = isHinted
                                  ? _BlockTheme(AppColors.accent, Colors.white, AppColors.accent.withValues(alpha: 0.8))
                                  : _blockThemes[idx % _blockThemes.length];

                              final left = rect.minCol * cellSize + 2;
                              final top = rect.minRow * cellSize + 2;
                              final width = rect.width * cellSize - 4;
                              final height = rect.height * cellSize - 4;

                              return Positioned(
                                left: left,
                                top: top,
                                width: math.max(0, width),
                                height: math.max(0, height),
                                child: IgnorePointer(
                                  child: TweenAnimationBuilder<double>(
                                    key: ValueKey('${rect.minRow}_${rect.minCol}_${rect.maxRow}_${rect.maxCol}'),
                                    tween: Tween<double>(begin: 0.85, end: 1.0),
                                    duration: const Duration(milliseconds: 180),
                                    curve: const Cubic(0.34, 1.56, 0.64, 1.0),
                                    builder: (context, scale, child) {
                                      return Transform.scale(
                                        scale: scale,
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 150),
                                          decoration: BoxDecoration(
                                            color: blockTheme.bg,
                                            borderRadius: BorderRadius.circular(8),
                                            boxShadow: [
                                              BoxShadow(
                                                color: blockTheme.shadowColor,
                                                offset: const Offset(0, 4),
                                                blurRadius: 0,
                                              ),
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.1),
                                                offset: const Offset(0, 4),
                                                blurRadius: 6,
                                              ),
                                            ],
                                          ),
                                          child: isValidMatch
                                              ? Container(
                                                  decoration: BoxDecoration(
                                                    borderRadius: BorderRadius.circular(8),
                                                    gradient: LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end: Alignment.bottomRight,
                                                      colors: [
                                                        Colors.white.withValues(alpha: 0.25),
                                                        Colors.white.withValues(alpha: 0.0),
                                                        Colors.white.withValues(alpha: 0.15),
                                                      ],
                                                      stops: const [0.0, 0.4, 1.0],
                                                    ),
                                                  ),
                                                )
                                              : null,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            }),

                            if (state.undoingRect != null)
                              _UndoRibbonTrailWidget(
                                rect: state.undoingRect!,
                                cellSize: cellSize,
                              ),

                            if (state.previewRect != null)
                              _DragPreviewWidget(
                                rect: state.previewRect!,
                                cellSize: cellSize,
                              ),

                            IgnorePointer(
                              child: Column(
                                children: List.generate(N, (r) {
                                  return Expanded(
                                    child: Row(
                                      children: List.generate(N, (c) {
                                        final number = level.numbers[r][c];

                                        if (number <= 0) {
                                          return const Expanded(child: SizedBox.shrink());
                                        }

                                        final rectIdx = state.placedRects.indexWhere((rect) => rect.contains(r, c));
                                        final isValidLock = rectIdx >= 0 && CellRules.isValidBlock(state.placedRects[rectIdx], level);
                                        final textColor = rectIdx >= 0
                                            ? _blockThemes[rectIdx % _blockThemes.length].textColor
                                            : (isDark ? Colors.white : const Color(0xFF2D2D2D));

                                        return Expanded(
                                          child: Center(
                                            child: FittedBox(
                                              child: Padding(
                                                padding: const EdgeInsets.all(4.0),
                                                child: AnimatedScale(
                                                  scale: isValidLock ? 1.15 : 1.0,
                                                  duration: const Duration(milliseconds: 200),
                                                  child: Text(
                                                    '$number',
                                                    style: TextStyle(
                                                      fontSize: cellSize * 0.42,
                                                      fontWeight: FontWeight.bold,
                                                      color: textColor,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  );
                                }),
                              ),
                            ),

                            if (state.previewRect != null && _dragPosition != null)
                              Positioned(
                                left: _dragPosition!.dx.clamp(24.0, sideLength - 24.0),
                                top: _dragPosition!.dy - 52,
                                child: FractionalTranslation(
                                  translation: const Offset(-0.5, -0.5),
                                  child: IgnorePointer(
                                    child: TweenAnimationBuilder<double>(
                                      key: const ValueKey('floating_indicator_pickup'),
                                      tween: Tween<double>(begin: 0.75, end: 1.0),
                                      duration: const Duration(milliseconds: 150),
                                      curve: Curves.easeOut,
                                      builder: (context, scale, child) {
                                        return Transform.scale(
                                          scale: scale,
                                          child: child,
                                        );
                                      },
                                      child: Container(
                                        width: 46,
                                        height: 46,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: AppColors.border,
                                            width: 2.0,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppColors.headingDark.withValues(alpha: 0.18),
                                              offset: const Offset(0, 4),
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                        child: Text(
                                          '${state.previewRect!.area}',
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.headingDark,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        if (state.isComplete)
          _buildCompletionBottomBar(state)
        else ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: (state.canUndo && !state.isComplete)
                    ? () {
                        AppHaptics.lightImpact();
                        ref.read(gameViewModelProvider.notifier).undo();
                      }
                    : null,
                child: Opacity(
                  opacity: (state.canUndo && !state.isComplete) ? 1.0 : 0.35,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: (state.canUndo && !state.isComplete)
                            ? AppColors.border
                            : AppColors.border.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.headingDark.withValues(alpha: 0.08),
                          offset: const Offset(0, 3),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.undo_rounded,
                          color: AppColors.headingDark,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Undo',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.headingDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (ref.watch(settingsProvider).isHintEnabled) ...[
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: (state.hintsRemaining > 0 && !state.isComplete)
                      ? () => ref.read(gameViewModelProvider.notifier).revealHint()
                      : null,
                  child: Opacity(
                    opacity: (state.hintsRemaining > 0 && !state.isComplete) ? 1.0 : 0.35,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: state.hintsRemaining > 0
                              ? AppColors.border
                              : AppColors.border.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.headingDark.withValues(alpha: 0.08),
                            offset: const Offset(0, 3),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.lightbulb_rounded,
                            color: Color(0xFFFFCC00),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Hint (${state.hintsRemaining}/2)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.headingDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Drag across grid to form blocks  |  Tap block to remove',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.subtext,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
    double iconSize = 20,
    bool enabled = true,
  }) {
    return GestureDetector(
      onTap: enabled
          ? () {
              AppHaptics.selectionClick();
              onTap();
            }
          : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.35,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.border,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.headingDark.withValues(alpha: 0.08),
                offset: const Offset(0, 3),
                blurRadius: 4,
              ),
            ],
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: AppColors.headingDark,
          ),
        ),
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _stat(String label, String value, IconData icon) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: AppColors.headingDark,
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.headingDark,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            color: AppColors.subtext,
          ),
        ),
      ],
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 32,
      color: AppColors.gridLines,
    );
  }

  Future<void> _onLevelComplete(GameViewModelState state) async {
    await ref.read(gameViewModelProvider.notifier).completeLevel();
  }

  Widget _buildCompletionBottomBar(GameViewModelState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Congratulations!',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.headingDark,
            ),
          ),
          const SizedBox(height: 10),
          TangibleButton(
            text: state.isRandomMode ? 'Play Again' : 'Next Level',
            height: 42,
            backgroundColor: AppColors.primary,
            textColor: AppColors.headingDark,
            borderColor: AppColors.border,
            onPressed: () {
              final notifier = ref.read(gameViewModelProvider.notifier);
              if (state.isRandomMode) {
                notifier.loadRandomLevel(state.randomDifficulty ?? 'Easy');
              } else {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => GameView(levelNumber: widget.levelNumber + 1),
                  ),
                );
              }
            },
          ),
          const SizedBox(height: 8),
          TangibleButton(
            text: 'Home',
            isSecondary: true,
            height: 42,
            backgroundColor: AppColors.surface,
            textColor: AppColors.headingDark,
            borderColor: AppColors.border,
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(height: 8),
          TangibleButton(
            text: 'Buy Me a Coffee',
            isSecondary: true,
            height: 42,
            backgroundColor: AppColors.surface,
            textColor: AppColors.headingDark,
            borderColor: AppColors.border,
            onPressed: _openKoFiUrl,
          ),
        ],
      ),
    );
  }

  Future<void> _openKoFiUrl() async {
    final Uri uri = Uri.parse('https://ko-fi.com/sidhant947');
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      } catch (_) {}
    }
  }

  Future<void> _confirmLeave() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Leave game?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.headingDark,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Are you sure you want to exit the current puzzle?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.subtext,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TangibleButton(
                      text: 'Stay',
                      isSecondary: true,
                      height: 44,
                      onPressed: () => Navigator.pop(dialogContext, false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TangibleButton(
                      text: 'Leave',
                      backgroundColor: AppColors.primary,
                      textColor: AppColors.headingDark,
                      borderColor: AppColors.border,
                      height: 44,
                      onPressed: () => Navigator.pop(dialogContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (shouldLeave == true && mounted) {
      Navigator.pop(context);
    }
  }
}

class ConfettiParticle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  double rotation;
  double rotationSpeed;
  Color color;
  bool isCircle;

  ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.rotation,
    required this.rotationSpeed,
    required this.color,
    required this.isCircle,
  });

  void update(double dt) {
    x += vx * dt;
    y += vy * dt;
    vy += 300.0 * dt;
    vx *= math.pow(0.98, dt * 60);
    vy *= math.pow(0.98, dt * 60);
    rotation += rotationSpeed * dt;
  }
}

class ConfettiExplosion extends StatefulWidget {
  final bool trigger;
  const ConfettiExplosion({super.key, required this.trigger});

  @override
  State<ConfettiExplosion> createState() => _ConfettiExplosionState();
}

class _ConfettiExplosionState extends State<ConfettiExplosion>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<ConfettiParticle> _particles = [];
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..addListener(_tick);

    if (widget.trigger) {
      _burst();
    }
  }

  @override
  void didUpdateWidget(covariant ConfettiExplosion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger && !oldWidget.trigger) {
      _burst();
    }
  }

  void _burst() {
    _particles.clear();
    final List<Color> colors = [
      Colors.white,
      Colors.white70,
      Colors.white54,
      Colors.white30,
      const Color(0xFF888888),
      const Color(0xFFCCCCCC),
      const Color(0xFF555555),
      const Color(0xFFAAAAAA),
    ];

    for (int i = 0; i < 80; i++) {
      final double angle = _random.nextDouble() * 2 * math.pi;
      final double speed = 150 + _random.nextDouble() * 250;
      _particles.add(ConfettiParticle(
        x: 0.5,
        y: 0.4,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 150,
        size: 6 + _random.nextDouble() * 8,
        rotation: _random.nextDouble() * 2 * math.pi,
        rotationSpeed: (_random.nextDouble() - 0.5) * 10,
        color: colors[_random.nextInt(colors.length)],
        isCircle: _random.nextBool(),
      ));
    }
    _controller.forward(from: 0.0);
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      for (final p in _particles) {
        p.update(0.016);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.isAnimating) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: ConfettiPainter(particles: _particles),
      ),
    );
  }
}

class ConfettiPainter extends CustomPainter {
  final List<ConfettiParticle> particles;
  ConfettiPainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final double px = p.x * size.width;
      final double py = p.y * size.height;

      if (px < 0 || px > size.width || py > size.height) continue;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation);

      final Paint paint = Paint()..color = p.color;

      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.6),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ConfettiPainter oldDelegate) => true;
}

class _UndoRibbonTrailWidget extends StatelessWidget {
  const _UndoRibbonTrailWidget({
    required this.rect,
    required this.cellSize,
  });

  final RectBlock rect;
  final double cellSize;

  @override
  Widget build(BuildContext context) {
    final startLeft = rect.minCol * cellSize + 2;
    final startTop = rect.minRow * cellSize + 2;
    final startWidth = math.max(0.0, rect.width * cellSize - 4);
    final startHeight = math.max(0.0, rect.height * cellSize - 4);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 1.0, end: 0.0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInCubic,
      builder: (context, progress, child) {
        final currentWidth = math.max(0.0, cellSize - 4 + (startWidth - (cellSize - 4)) * progress);
        final currentHeight = math.max(0.0, cellSize - 4 + (startHeight - (cellSize - 4)) * progress);

        return Positioned(
          left: startLeft,
          top: startTop,
          width: currentWidth,
          height: currentHeight,
          child: IgnorePointer(
            child: Opacity(
              opacity: progress.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DragPreviewWidget extends StatefulWidget {
  const _DragPreviewWidget({required this.rect, required this.cellSize});
  final RectBlock rect;
  final double cellSize;

  @override
  State<_DragPreviewWidget> createState() => _DragPreviewWidgetState();
}

class _DragPreviewWidgetState extends State<_DragPreviewWidget> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.rect.minCol * widget.cellSize + 2;
    final top = widget.rect.minRow * widget.cellSize + 2;
    final width = math.max(0.0, widget.rect.width * widget.cellSize - 4);
    final height = math.max(0.0, widget.rect.height * widget.cellSize - 4);

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 180),
      curve: const Cubic(0.34, 1.56, 0.64, 1.0),
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.92, end: 1.0),
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          builder: (context, scale, child) {
            return Transform.scale(
              scale: scale,
              child: child,
            );
          },
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final alpha = 0.35 + 0.2 * _controller.value;
              return Container(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: alpha),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.5 * _controller.value),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
