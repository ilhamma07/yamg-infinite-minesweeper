import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants.dart';
import '../domain/camera_state.dart';

/// Provides and manages the camera (pan/zoom) state.
final cameraProvider =
    StateNotifierProvider<CameraNotifier, CameraState>((ref) {
  return CameraNotifier();
});

class CameraNotifier extends StateNotifier<CameraState> {
  CameraNotifier() : super(const CameraState());

  /// Pan the camera by a delta in screen coordinates.
  void pan(double dx, double dy) {
    state = state.copyWith(
      offsetX: state.offsetX + dx,
      offsetY: state.offsetY + dy,
    );
  }

  /// Set zoom level, clamped to allowed range.
  void setZoom(double newZoom, {double? focalX, double? focalY}) {
    final clamped = newZoom.clamp(kMinZoom, kMaxZoom);
    if (clamped == state.zoom) return;

    if (focalX != null && focalY != null) {
      // Adjust offset so the focal point stays in the same position
      final zoomRatio = clamped / state.zoom;
      final newOffsetX = focalX - (focalX - state.offsetX) * zoomRatio;
      final newOffsetY = focalY - (focalY - state.offsetY) * zoomRatio;
      state = state.copyWith(
        offsetX: newOffsetX,
        offsetY: newOffsetY,
        zoom: clamped,
      );
    } else {
      state = state.copyWith(zoom: clamped);
    }
  }

  /// Reset camera to origin.
  void reset() {
    state = const CameraState();
  }

  /// Smoothly center the camera on a specific grid cell.
  /// [screenWidth] and [screenHeight] are needed to calculate the center.
  void panToCell(int cellX, int cellY, double screenWidth, double screenHeight) {
    final sc = kCellSize * state.zoom;
    // Target: cell center lands at screen center
    final targetOffsetX = screenWidth / 2 - (cellX + 0.5) * sc;
    final targetOffsetY = screenHeight / 2 - (cellY + 0.5) * sc;
    state = state.copyWith(
      offsetX: targetOffsetX,
      offsetY: targetOffsetY,
    );
  }

  /// Restore camera state from a saved game.
  void loadState(CameraState savedState) {
    state = savedState;
  }
}
