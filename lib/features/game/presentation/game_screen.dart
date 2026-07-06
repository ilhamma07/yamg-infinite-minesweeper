import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../../../core/theme.dart';
import '../../settings/application/theme_provider.dart';
import '../application/camera_provider.dart';
import '../application/game_provider.dart';
import '../domain/camera_state.dart';
import '../domain/cell_state.dart';
import '../domain/game_state.dart';
import '../domain/world_generator.dart';
import 'widgets/game_hud.dart';
import 'widgets/game_over_overlay.dart';
import 'widgets/pause_menu_overlay.dart';

/// The main (and only) game screen.
///
/// Renders the entire grid via a single [CustomPainter] to eliminate
/// per-widget device-pixel rounding jitter. Tap hit-testing is done
/// manually by converting screen coordinates to grid coordinates.
///
/// Controls:
///   - Tap        → place / remove flag
///   - Double tap → reveal cell (or chord reveal on numbered cell)
///   - Drag       → pan camera
///   - Pinch      → zoom camera
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  double _lastScale = 1.0;
  bool _isPaused = false;

  /// Timestamp when the last pan/scale gesture ended.
  /// Used to suppress accidental taps immediately after dragging.
  int _lastScaleEndMs = 0;

  /// Minimum delay (ms) after a pan before taps are accepted.
  static const int _tapCooldownMs = 100;

  @override
  Widget build(BuildContext context) {
    final camera = ref.watch(cameraProvider);
    final game = ref.watch(gameProvider);
    final world = ref.watch(worldGeneratorProvider);
    final themeType = ref.watch(themeProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          // --- Infinite Grid (single CustomPainter) ---
          GestureDetector(
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            onDoubleTapDown: (details) => _onDoubleTap(details.localPosition),
            onTapUp: (details) => _onTap(details.localPosition),
            child: SizedBox.expand(
              child: CustomPaint(
                painter: _GridPainter(
                  camera: camera,
                  game: game,
                  world: world,
                  themeType: themeType,
                ),
                size: Size.infinite,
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
                onPause: game.isPlaying ? () => setState(() => _isPaused = true) : null,
              ),
            ),
          ),

          // --- Game Over ---
          if (game.isGameOver) const GameOverOverlay(),

          // --- Pause Menu ---
          if (_isPaused && !game.isGameOver)
            PauseMenuOverlay(
              onResume: () => setState(() => _isPaused = false),
            ),
        ],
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

  /// Whether enough time has passed since the last pan for a tap
  /// to be considered intentional.
  bool get _tapAllowed =>
      DateTime.now().millisecondsSinceEpoch - _lastScaleEndMs > _tapCooldownMs;

  /// Convert a screen position to grid coordinates.
  (int, int) _screenToGrid(Offset screenPos) {
    final camera = ref.read(cameraProvider);
    final worldX = (screenPos.dx - camera.offsetX) / (kCellSize * camera.zoom);
    final worldY = (screenPos.dy - camera.offsetY) / (kCellSize * camera.zoom);
    return (worldX.floor(), worldY.floor());
  }

  /// Single tap → chord reveal on revealed numbered cell, flag otherwise.
  /// On the very first tap of a new game, reveal instead of flagging so
  /// the player can start with a single tap.
  void _onTap(Offset position) {
    if (!_tapAllowed) return;
    final (x, y) = _screenToGrid(position);
    final game = ref.read(gameProvider);
    final key = CellState.key(x, y);
    final cell = game.revealedCells[key];

    // If tapping a revealed numbered cell → chord reveal
    if (cell != null &&
        cell.status == CellStatus.revealed &&
        cell.adjacentMines > 0) {
      HapticFeedback.mediumImpact();
      ref.read(gameProvider.notifier).revealCell(x, y);
      return;
    }

    // First tap of a new game → reveal (not flag)
    if (game.totalRevealed == 0 && cell == null) {
      HapticFeedback.mediumImpact();
      ref.read(gameProvider.notifier).revealCell(x, y);
      return;
    }

    // Otherwise → toggle flag
    HapticFeedback.lightImpact();
    ref.read(gameProvider.notifier).toggleFlag(x, y);
  }

  /// Double tap → reveal hidden cell.
  void _onDoubleTap(Offset position) {
    if (!_tapAllowed) return;
    final (x, y) = _screenToGrid(position);
    HapticFeedback.mediumImpact();
    ref.read(gameProvider.notifier).revealCell(x, y);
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
  });

  final CameraState camera;
  final GameState game;
  final WorldGenerator world;
  final GameThemeType themeType;

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = camera.zoom;
    final ox = camera.offsetX;
    final oy = camera.offsetY;
    final sc = kCellSize * zoom; // scaled cell size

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
          canvas.drawRRect(rect, hiddenBorderPaint);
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
        if (hasStarted &&
            x == game.safeCenterX &&
            y == game.safeCenterY) {
          _drawOriginMarker(canvas, sx, sy, cellW, cellH, originBorderPaint);
        }
      }
    }
  }

  void _drawNumber(
      Canvas canvas, double x, double y, double w, double h, int count) {
    final color = AppTheme.colorForNumber(count);
    final tp = TextPainter(
      text: TextSpan(
        text: '$count',
        style: TextStyle(
          color: color,
          fontSize: h * 0.45,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(x + (w - tp.width) / 2, y + (h - tp.height) / 2),
    );
  }

  void _drawMineIcon(Canvas canvas, double x, double y, double w, double h) {
    // Draw an X shape for mines
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = max(w * 0.08, 1.5)
      ..strokeCap = StrokeCap.round;
    final inset = w * 0.28;
    canvas.drawLine(
      Offset(x + inset, y + inset),
      Offset(x + w - inset, y + h - inset),
      paint,
    );
    canvas.drawLine(
      Offset(x + w - inset, y + inset),
      Offset(x + inset, y + h - inset),
      paint,
    );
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
  void _drawOriginMarker(
      Canvas canvas, double x, double y, double w, double h, Paint paint) {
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
    canvas.drawLine(
        Offset(x, y + h), Offset(x + tickLen, y + h), tickPaint);
    canvas.drawLine(
        Offset(x, y + h), Offset(x, y + h - tickLen), tickPaint);
    // Bottom-right corner
    canvas.drawLine(
        Offset(x + w, y + h), Offset(x + w - tickLen, y + h), tickPaint);
    canvas.drawLine(
        Offset(x + w, y + h), Offset(x + w, y + h - tickLen), tickPaint);
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) =>
      camera != oldDelegate.camera ||
      game != oldDelegate.game ||
      themeType != oldDelegate.themeType;
}
