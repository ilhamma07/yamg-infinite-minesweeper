import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/theme.dart';
import '../../settings/application/feedback_provider.dart';
import '../../settings/application/theme_provider.dart';
import '../application/camera_provider.dart';
import '../application/game_provider.dart';
import '../application/save_game_provider.dart';
import '../application/score_provider.dart';
import '../domain/camera_state.dart';
import '../domain/cell_state.dart';
import '../domain/game_state.dart';
import '../domain/power_up.dart';
import '../domain/world_generator.dart';
import 'widgets/game_hud.dart';
import 'widgets/game_over_overlay.dart';
import 'widgets/pause_menu_overlay.dart';
import '../../shop/presentation/shop_screen.dart';

/// The main (and only) game screen.
///
/// Renders the entire grid via a single [CustomPainter] to eliminate
/// per-widget device-pixel rounding jitter. Tap hit-testing is done
/// manually by converting screen coordinates to grid coordinates.
///
/// Controls are symmetric: tap does the primary action, long-press does the
/// secondary (inverse) action. Which is which depends on [revealOnTapProvider].
///
/// Default scheme (flag on tap):
///   - Tap        → place / remove flag
///   - Long-press → reveal cell (or chord reveal on numbered cell)
///
/// When [revealOnTapProvider] is enabled:
///   - Tap        → reveal cell (or chord reveal on numbered cell)
///   - Long-press → place / remove flag
///
/// In both schemes: drag pans the camera, pinch zooms.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> with WidgetsBindingObserver {
  double _lastScale = 1.0;
  bool _isPaused = false;
  bool _lifeSavedVisible = false;
  bool _popupIsRevive = false;
  bool _revivePopupShown = false;
  int _lastLifeSavedCount = 0;

  /// Timestamp when the last pan/scale gesture ended.
  /// Used to suppress accidental taps immediately after dragging.
  int _lastScaleEndMs = 0;

  /// Minimum delay (ms) after a pan before taps are accepted.
  static const int _tapCooldownMs = 100;

  /// Track pointer down to detect taps vs drags.
  Offset? _pointerDownPos;
  static const double _tapMoveSlopPx = 15.0;

  /// Long-press detection, used for the secondary action (the inverse of
  /// the tap action under the current control scheme).
  Timer? _longPressTimer;
  bool _longPressFired = false;
  static const int _longPressMs = 450;

  /// Cells to briefly highlight when a chord can't fire (too few flags).
  /// Cleared by [_highlightTimer] after [_highlightMs].
  Set<String>? _highlightCells;
  Timer? _highlightTimer;
  static const int _highlightMs = 400;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _highlightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      final game = ref.read(gameProvider);
      if (game.isPlaying && !_isPaused) {
        setState(() => _isPaused = true);
      }
      // Persist progress so a swipe-kill / OS eviction doesn't lose the run.
      // Pausing alone doesn't save — only the pause menu's "go home" did.
      if (state == AppLifecycleState.paused) {
        _persistProgress();
      }
    }
  }

  /// Save the in-progress run to the same store the pause menu uses.
  void _persistProgress() {
    final game = ref.read(gameProvider);
    if (!(game.isPlaying && game.hasStarted)) return;
    final score = ref.read(scoreProvider);
    final camera = ref.read(cameraProvider);
    if (game.isDaily) {
      ref.read(dailySaveProvider.notifier).save(game: game, score: score, camera: camera);
    } else {
      ref.read(saveGameProvider.notifier).save(game: game, score: score, camera: camera);
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = ref.watch(cameraProvider);
    final game = ref.watch(gameProvider);
    final world = ref.watch(worldGeneratorProvider);
    final themeType = ref.watch(themeProvider);

    // Show popup when a life is consumed
    if (game.lifeSavedCount > _lastLifeSavedCount && game.isPlaying) {
      _lastLifeSavedCount = game.lifeSavedCount;
      _showLifeSavedPopup(isRevive: false);
    }

    // Show popup once when the run is revived via a rewarded ad.
    if (game.hasRevivedThisRun && game.isPlaying && !_revivePopupShown) {
      _revivePopupShown = true;
      _showLifeSavedPopup(isRevive: true);
    } else if (!game.hasRevivedThisRun) {
      _revivePopupShown = false;
    }

    return PopScope(
      canPop: !game.isPlaying || _isPaused,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && game.isPlaying && !_isPaused) {
          setState(() => _isPaused = true);
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        body: Stack(
          children: [
            // --- Infinite Grid (single CustomPainter) ---
            // Listener handles raw pointer events for taps (bypasses
            // gesture arena so scale can't swallow quick second taps).
            // GestureDetector only handles pan/zoom.
            Listener(
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerUp,
              child: GestureDetector(
                onScaleStart: _onScaleStart,
                onScaleUpdate: _onScaleUpdate,
                onScaleEnd: _onScaleEnd,
                child: SizedBox.expand(
                  child: CustomPaint(
                    painter: _GridPainter(
                      camera: camera,
                      game: game,
                      world: world,
                      themeType: themeType,
                      highlightCells: _highlightCells,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),

            // --- HUD ---
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: GameHud(
                  isDaily: game.isDaily,
                  onPause: game.isPlaying ? () => setState(() => _isPaused = true) : null,
                  onHintUsed: game.isPlaying && !game.isDaily ? _onHintUsed : null,
                  onBuy: game.isDaily ? null : () {
                    Navigator.of(
                      context,
                    ).push(MaterialPageRoute<void>(builder: (_) => const ShopScreen(showBackButton: true)));
                  },
                ),
              ),
            ),

            // --- Double Score Indicator (bottom of screen) ---
            if (game.isDoubleScoreActive && !game.isDaily)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.powerUpDouble.withValues(alpha: 0.15),
                        border: Border.all(
                          color: AppTheme.powerUpDouble.withValues(alpha: 0.5),
                          width: 1,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.bolt, color: AppTheme.powerUpDouble, size: 18),
                          const SizedBox(width: 6),
                          Text(
                            '2x SCORE',
                            style: TextStyle(
                              color: AppTheme.powerUpDouble,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${game.doubleScoreLeft}',
                            style: TextStyle(
                              color: AppTheme.powerUpDouble.withValues(alpha: 0.7),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // --- Game Over ---
            if (game.isGameOver) const GameOverOverlay(),

            // --- Life Saved Popup ---
            if (_lifeSavedVisible && !game.isDaily)
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.scale(scale: 0.8 + 0.2 * value, child: child),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.overlayBackground,
                      border: Border.all(
                        color: AppTheme.powerUpLife.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _popupIsRevive ? Icons.play_circle_outline : Icons.favorite,
                          color: AppTheme.powerUpLife,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _popupIsRevive ? 'REVIVED!' : 'LIFE SAVED!',
                          style: TextStyle(
                            color: AppTheme.powerUpLife,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _popupIsRevive
                              ? 'Back in the game, keep going'
                              : 'You hit a mine but survived',
                          style: TextStyle(
                            color: AppTheme.hudText.withValues(alpha: 0.7),
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // --- Pause Menu ---
            if (_isPaused && !game.isGameOver)
              PauseMenuOverlay(onResume: () => setState(() => _isPaused = false)),
          ],
        ),
      ),
    );
  }

  // ── Gesture handlers ──────────────────────────────────────────

  void _onScaleStart(ScaleStartDetails details) {
    _lastScale = ref.read(cameraProvider).zoom;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final cam = ref.read(cameraProvider.notifier);
    cam.pan(details.focalPointDelta.dx, details.focalPointDelta.dy);

    if (details.scale != 1.0) {
      cam.setZoom(
        _lastScale * details.scale,
        focalX: details.focalPoint.dx,
        focalY: details.focalPoint.dy,
      );
    }
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _lastScaleEndMs = DateTime.now().millisecondsSinceEpoch;
  }

  void _showLifeSavedPopup({required bool isRevive}) {
    if (_lifeSavedVisible) return;
    setState(() {
      _lifeSavedVisible = true;
      _popupIsRevive = isRevive;
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _lifeSavedVisible = false);
    });
  }

  /// Use a hint and pan the camera to the revealed cell.
  void _onHintUsed() {
    final result = ref.read(gameProvider.notifier).useHint();
    if (result == null) return;
    final (hx, hy) = result;
    final size = MediaQuery.of(context).size;
    ref.read(cameraProvider.notifier).panToCell(hx, hy, size.width, size.height);
  }

  /// Whether enough time has passed since the last pan for a tap
  /// to be considered intentional.
  bool get _tapAllowed => DateTime.now().millisecondsSinceEpoch - _lastScaleEndMs > _tapCooldownMs;

  /// Convert a screen position to grid coordinates.
  (int, int) _screenToGrid(Offset screenPos) {
    final camera = ref.read(cameraProvider);
    final worldX = (screenPos.dx - camera.offsetX) / (kCellSize * camera.zoom);
    final worldY = (screenPos.dy - camera.offsetY) / (kCellSize * camera.zoom);
    return (worldX.floor(), worldY.floor());
  }

  /// Raw pointer down — record position for tap-vs-drag check.
  ///
  /// Both control schemes are symmetric: a tap performs the primary action
  /// and a long-press performs the secondary action. Which is reveal and
  /// which is flag depends on [revealOnTapProvider].
  void _onPointerDown(PointerDownEvent event) {
    _pointerDownPos = event.localPosition;
    _longPressFired = false;
    _longPressTimer?.cancel();

    final downPos = event.localPosition;
    _longPressTimer = Timer(const Duration(milliseconds: _longPressMs), () {
      // A drag cancels the timer (see _onPointerMove), so if it fires the
      // finger is still down and hasn't moved past the slop. Just gate on
      // the post-pan cooldown.
      if (_pointerDownPos == null) return;
      if (!_tapAllowed) return;
      _longPressFired = true;
      final (x, y) = _screenToGrid(downPos);
      // Long-press = secondary action (the inverse of tap).
      if (ref.read(revealOnTapProvider)) {
        _flag(x, y);
      } else {
        _reveal(x, y);
      }
    });
  }

  /// Track pointer movement so a drag cancels the pending long-press.
  void _onPointerMove(PointerMoveEvent event) {
    if (_pointerDownPos == null) return;
    if ((event.localPosition - _pointerDownPos!).distance > _tapMoveSlopPx) {
      _longPressTimer?.cancel();
    }
  }

  /// Raw pointer up — if the finger didn't move much, treat as a tap.
  /// Bypasses the gesture arena so scale gestures can't swallow it.
  void _onPointerUp(PointerUpEvent event) {
    _longPressTimer?.cancel();
    final downPos = _pointerDownPos;
    if (downPos == null) return;
    _pointerDownPos = null;

    // A long-press already handled this cell — don't also treat it as a tap.
    if (_longPressFired) {
      _longPressFired = false;
      return;
    }

    // Ignore if finger dragged (it was a scroll, not a tap).
    if ((event.localPosition - downPos).distance > _tapMoveSlopPx) return;

    // Ignore taps right after a pan gesture ended.
    if (!_tapAllowed) return;

    final (x, y) = _screenToGrid(event.localPosition);

    // Tap = primary action.
    if (ref.read(revealOnTapProvider)) {
      _reveal(x, y);
    } else {
      final game = ref.read(gameProvider);
      final cell = game.revealedCells[CellState.key(x, y)];
      // Tapping a revealed numbered cell chord-reveals its neighbors when it
      // has enough surrounding flags, otherwise highlights the covered ones.
      if (cell != null && cell.status == CellStatus.revealed && cell.adjacentMines > 0) {
        _tryChordOrHighlight(x, y, cell.adjacentMines);
      } else if (game.totalRevealed == 0) {
        // First tap of a new game must reveal (there's nothing to flag yet).
        _reveal(x, y);
      } else {
        _flag(x, y);
      }
    }
  }

  /// Reveal a cell, first unflagging it if needed so a flagged cell can still
  /// be opened via the reveal action. [GameNotifier.revealCell] already
  /// handles chord reveal on numbered cells and the first-tap safe zone.
  void _reveal(int x, int y) {
    final game = ref.read(gameProvider);
    final cell = game.revealedCells[CellState.key(x, y)];
    if (cell != null && cell.status == CellStatus.flagged) {
      ref.read(gameProvider.notifier).toggleFlag(x, y);
    }
    // Chording a revealed numbered cell highlights covered neighbors when it
    // doesn't have enough flags to fire.
    if (cell != null && cell.status == CellStatus.revealed && cell.adjacentMines > 0) {
      _tryChordOrHighlight(x, y, cell.adjacentMines);
      return;
    }
    ref.read(gameProvider.notifier).revealCell(x, y);
  }

  /// Chord-reveal (x, y) if enough neighbors are flagged, otherwise briefly
  /// highlight the covered neighbors a chord would open.
  void _tryChordOrHighlight(int x, int y, int requiredFlags) {
    // ponytail: mirrors the notifier's private flag count (6 lines) rather
    // than plumbing a result out of revealCell/_chordReveal.
    final cells = ref.read(gameProvider).revealedCells;
    var flagCount = 0;
    final covered = <String>{};
    for (final (dx, dy) in kNeighborOffsets) {
      final nKey = CellState.key(x + dx, y + dy);
      final n = cells[nKey];
      if (n?.status == CellStatus.flagged) {
        flagCount++;
      } else if (n == null) {
        covered.add(nKey);
      }
    }

    if (flagCount >= requiredFlags) {
      ref.read(gameProvider.notifier).revealCell(x, y);
      return;
    }

    if (covered.isEmpty) return;
    _highlightTimer?.cancel();
    setState(() => _highlightCells = covered);
    ref.read(feedbackProvider).fire(FeedbackEvent.flag);
    _highlightTimer = Timer(const Duration(milliseconds: _highlightMs), () {
      if (mounted) setState(() => _highlightCells = null);
    });
  }

  void _flag(int x, int y) {
    ref.read(gameProvider.notifier).toggleFlag(x, y);
  }
}

// ═══════════════════════════════════════════════════════════════════
//  Custom Painter — renders ALL cells on one canvas, zero jitter.
// ═══════════════════════════════════════════════════════════════════

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.camera,
    required this.game,
    required this.world,
    required this.themeType,
    this.highlightCells,
  });

  final CameraState camera;
  final GameState game;
  final WorldGenerator world;
  final GameThemeType themeType;

  /// Keys of hidden cells to overpaint with an accent tint (transient chord
  /// feedback). Null when nothing is highlighted.
  final Set<String>? highlightCells;

  /// Cached TextPainters keyed by (text, fontSize rounded to 1 decimal).
  /// Reused across paint calls when zoom hasn't changed.
  static final Map<(String, double), TextPainter> _textCache = {};
  static double _lastCacheZoom = -1;
  static GameThemeType? _lastCacheTheme;

  TextPainter _getCachedText(String text, double fontSize, Color color) {
    final key = (text, (fontSize * 10).roundToDouble() / 10);
    final cached = _textCache[key];
    if (cached != null) return cached;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _textCache[key] = tp;
    return tp;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = camera.zoom;
    final ox = camera.offsetX;
    final oy = camera.offsetY;
    final sc = kCellSize * zoom; // scaled cell size

    // Invalidate text cache when zoom or theme changes.
    if (zoom != _lastCacheZoom || themeType != _lastCacheTheme) {
      _textCache.clear();
      _lastCacheZoom = zoom;
      _lastCacheTheme = themeType;
    }

    // Visible cell range
    final startX = ((-ox) / sc).floor() - 1;
    final startY = ((-oy) / sc).floor() - 1;
    final endX = startX + (size.width / sc).ceil() + 2;
    final endY = startY + (size.height / sc).ceil() + 2;

    // Inset between cells (gap)
    final gap = sc * 0.02;
    final radius = sc * 0.1;

    // Pre-create paints
    final hiddenPaint = Paint()..color = AppTheme.cellHidden;
    final hiddenBorderPaint = Paint()
      ..color = AppTheme.cellHiddenBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = sc * 0.02;
    final revealedPaint = Paint()..color = AppTheme.cellRevealed;
    final revealedBorderPaint = Paint()
      ..color = AppTheme.cellRevealedBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = sc * 0.02;
    final minePaint = Paint()..color = AppTheme.cellMine;
    final mineBorderPaint = Paint()
      ..color = AppTheme.cellMine.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = sc * 0.02;
    final flaggedPaint = Paint()..color = AppTheme.cellFlagged;
    final flaggedBorderPaint = Paint()
      ..color = AppTheme.cellFlagged.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = sc * 0.02;
    final highlightPaint = Paint()..color = AppTheme.hudAccent.withValues(alpha: 0.35);
    // Frontier: hidden cells touching a revealed one get a brighter, thicker
    // border. Full opacity so it stays visible on light themes' pale cells.
    final frontierBorderPaint = Paint()
      ..color = AppTheme.hudAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = sc * 0.04;

    // Subtle background grid lines
    final gridLinePaint = Paint()
      ..color = AppTheme.cellHiddenBorder.withValues(alpha: 0.15)
      ..strokeWidth = 0.5;

    for (int x = startX; x <= endX; x++) {
      final lx = ox + x * sc;
      canvas.drawLine(Offset(lx, 0), Offset(lx, size.height), gridLinePaint);
    }
    for (int y = startY; y <= endY; y++) {
      final ly = oy + y * sc;
      canvas.drawLine(Offset(0, ly), Offset(size.width, ly), gridLinePaint);
    }

    // Origin marker paint (for the initial cell)
    final hasStarted = game.totalRevealed > 0;
    final originBorderPaint = Paint()
      ..color = AppTheme.hudAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = sc * 0.04;

    // Draw cells
    for (int y = startY; y <= endY; y++) {
      for (int x = startX; x <= endX; x++) {
        final sx = ox + x * sc + gap;
        final sy = oy + y * sc + gap;
        final cellW = sc - gap * 2;
        final cellH = sc - gap * 2;

        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(sx, sy, cellW, cellH),
          Radius.circular(radius),
        );

        final key = CellState.key(x, y);
        final cell = game.revealedCells[key];

        if (cell == null) {
          // Hidden cell
          canvas.drawRRect(rect, hiddenPaint);
          if (hasStarted && _touchesRevealed(x, y)) {
            // Inset by half the stroke width so it sits fully inside the cell,
            // otherwise adjacent frontier strokes bleed into the gap and merge.
            canvas.drawRRect(rect.deflate(sc * 0.02), frontierBorderPaint);
          } else {
            canvas.drawRRect(rect, hiddenBorderPaint);
          }
          if (highlightCells?.contains(key) ?? false) {
            canvas.drawRRect(rect, highlightPaint);
          }
          // Show power-up indicator on hidden cells near revealed cells
          // (within ~4 tiles). This gives players a hint about nearby
          // power-ups without letting them scan far-off unexplored areas.
          if (hasStarted && !game.isDaily && !game.collectedPowerUps.contains(key) && _isNearRevealed(x, y)) {
            final pu = world.powerUpAt(x, y);
            if (pu != null) {
              _drawPowerUpIcon(canvas, sx, sy, cellW, cellH, pu);
            }
          }
        } else if (cell.status == CellStatus.mine) {
          // Mine
          canvas.drawRRect(rect, minePaint);
          canvas.drawRRect(rect, mineBorderPaint);
          _drawMineIcon(canvas, sx, sy, cellW, cellH);
        } else if (cell.status == CellStatus.flagged) {
          // Flagged
          canvas.drawRRect(rect, flaggedPaint);
          canvas.drawRRect(rect, flaggedBorderPaint);
          _drawFlagIcon(canvas, sx, sy, cellW, cellH);
        } else if (cell.status == CellStatus.revealed) {
          // Revealed
          canvas.drawRRect(rect, revealedPaint);
          canvas.drawRRect(rect, revealedBorderPaint);
          if (cell.adjacentMines > 0) {
            _drawNumber(canvas, sx, sy, cellW, cellH, cell.adjacentMines);
          }
        }

        // Draw origin marker on the initial cell
        if (hasStarted && x == game.safeCenterX && y == game.safeCenterY) {
          _drawOriginMarker(canvas, sx, sy, cellW, cellH, originBorderPaint);
        }
      }
    }
  }

  void _drawNumber(Canvas canvas, double x, double y, double w, double h, int count) {
    final color = AppTheme.colorForNumber(count);
    final tp = _getCachedText('$count', h * 0.45, color);
    tp.paint(canvas, Offset(x + (w - tp.width) / 2, y + (h - tp.height) / 2));
  }

  void _drawMineIcon(Canvas canvas, double x, double y, double w, double h) {
    // Draw an X shape for mines
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = max(w * 0.08, 1.5)
      ..strokeCap = StrokeCap.round;
    final inset = w * 0.28;
    canvas.drawLine(Offset(x + inset, y + inset), Offset(x + w - inset, y + h - inset), paint);
    canvas.drawLine(Offset(x + w - inset, y + inset), Offset(x + inset, y + h - inset), paint);
  }

  void _drawFlagIcon(Canvas canvas, double x, double y, double w, double h) {
    final paint = Paint()..color = Colors.amber;
    // Flag pole
    final poleX = x + w * 0.45;
    final poleTop = y + h * 0.22;
    final poleBottom = y + h * 0.78;
    canvas.drawLine(
      Offset(poleX, poleTop),
      Offset(poleX, poleBottom),
      paint..strokeWidth = max(w * 0.06, 1.0),
    );
    // Flag triangle
    final flagPath = Path()
      ..moveTo(poleX, poleTop)
      ..lineTo(poleX + w * 0.28, poleTop + h * 0.13)
      ..lineTo(poleX, poleTop + h * 0.26)
      ..close();
    canvas.drawPath(flagPath, paint..style = PaintingStyle.fill);
  }

  /// Draw a distinctive marker on the initial (first-clicked) cell so the
  /// player can always identify their starting point and gauge distance.
  ///
  /// Renders a diamond shape with corner ticks — visible but non-intrusive.
  void _drawOriginMarker(Canvas canvas, double x, double y, double w, double h, Paint paint) {
    final cx = x + w / 2;
    final cy = y + h / 2;
    final inset = w * 0.12;

    // Diamond outline
    final diamond = Path()
      ..moveTo(cx, y + inset) // top
      ..lineTo(x + w - inset, cy) // right
      ..lineTo(cx, y + h - inset) // bottom
      ..lineTo(x + inset, cy) // left
      ..close();
    canvas.drawPath(diamond, paint);

    // Small corner ticks for extra visibility
    final tickLen = w * 0.12;
    final tickPaint = Paint()
      ..color = paint.color.withValues(alpha: 0.5)
      ..strokeWidth = paint.strokeWidth
      ..strokeCap = StrokeCap.round;

    // Top-left corner
    canvas.drawLine(Offset(x, y), Offset(x + tickLen, y), tickPaint);
    canvas.drawLine(Offset(x, y), Offset(x, y + tickLen), tickPaint);
    // Top-right corner
    canvas.drawLine(Offset(x + w, y), Offset(x + w - tickLen, y), tickPaint);
    canvas.drawLine(Offset(x + w, y), Offset(x + w, y + tickLen), tickPaint);
    // Bottom-left corner
    canvas.drawLine(Offset(x, y + h), Offset(x + tickLen, y + h), tickPaint);
    canvas.drawLine(Offset(x, y + h), Offset(x, y + h - tickLen), tickPaint);
    // Bottom-right corner
    canvas.drawLine(Offset(x + w, y + h), Offset(x + w - tickLen, y + h), tickPaint);
    canvas.drawLine(Offset(x + w, y + h), Offset(x + w, y + h - tickLen), tickPaint);
  }

  /// Draw a small power-up icon on a hidden cell.
  void _drawPowerUpIcon(Canvas canvas, double x, double y, double w, double h, PowerUpType type) {
    final cx = x + w / 2;
    final cy = y + h / 2;
    final r = w * 0.18;

    Color color;
    switch (type) {
      case PowerUpType.hint:
        color = AppTheme.powerUpHint;
      case PowerUpType.extraLife:
        color = AppTheme.powerUpLife;
      case PowerUpType.doubleScore:
        color = AppTheme.powerUpDouble;
    }

    // Glowing circle background
    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), r * 1.8, glowPaint);

    // Solid circle
    final circlePaint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, cy), r, circlePaint);

    // Use background color for inner icon — guarantees contrast
    final iconColor = AppTheme.background.withValues(alpha: 0.9);

    // Icon symbol inside the circle
    switch (type) {
      case PowerUpType.hint:
        // "?" shape
        final tp = _getCachedText('?', r * 1.4, iconColor);
        tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
      case PowerUpType.extraLife:
        // Heart shape (simplified as a small V + bumps)
        final heartSize = r * 0.7;
        final path = Path()
          ..moveTo(cx, cy + heartSize * 0.6)
          ..lineTo(cx - heartSize, cy - heartSize * 0.2)
          ..quadraticBezierTo(cx - heartSize, cy - heartSize * 0.9, cx, cy - heartSize * 0.3)
          ..quadraticBezierTo(
            cx + heartSize,
            cy - heartSize * 0.9,
            cx + heartSize,
            cy - heartSize * 0.2,
          )
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..color = iconColor
            ..style = PaintingStyle.fill,
        );
      case PowerUpType.doubleScore:
        // "2x" text
        final tp = _getCachedText('2x', r * 1.1, iconColor);
        tp.paint(canvas, Offset(cx - tp.width / 2, cy - tp.height / 2));
    }
  }

  /// Whether a hidden cell is near a revealed cell (within 4 tiles).
  /// Searches in expanding rings (distance 1, 2, 3, 4) so that cells
  /// on the frontier short-circuit after checking only 8 neighbours.
  bool _isNearRevealed(int x, int y) {
    const int maxRadius = 4;
    for (int r = 1; r <= maxRadius; r++) {
      // Walk the perimeter of the square at Chebyshev distance r.
      for (int d = -r; d <= r; d++) {
        // Top and bottom edges of the ring.
        if (_isRevealed(x + d, y - r) || _isRevealed(x + d, y + r)) {
          return true;
        }
        // Left and right edges (skip corners already covered above).
        if (d > -r && d < r) {
          if (_isRevealed(x - r, y + d) || _isRevealed(x + r, y + d)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  bool _isRevealed(int x, int y) {
    final cell = game.revealedCells[CellState.key(x, y)];
    return cell != null && cell.status == CellStatus.revealed;
  }

  /// Whether a hidden cell borders any revealed cell (the frontier edge).
  // ponytail: 8 map lookups per on-screen hidden cell — cheap, no caching.
  bool _touchesRevealed(int x, int y) {
    for (final (dx, dy) in kNeighborOffsets) {
      if (_isRevealed(x + dx, y + dy)) return true;
    }
    return false;
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      camera != oldDelegate.camera ||
      game != oldDelegate.game ||
      themeType != oldDelegate.themeType ||
      !setEquals(highlightCells, oldDelegate.highlightCells);
}
