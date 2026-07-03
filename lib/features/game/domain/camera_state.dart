import 'dart:ui';

/// Immutable camera/viewport state for pan and zoom.
class CameraState {
  const CameraState({
    this.offsetX = 0.0,
    this.offsetY = 0.0,
    this.zoom = 1.0,
  });

  /// Camera offset in world coordinates (pixels before zoom).
  final double offsetX;
  final double offsetY;

  /// Current zoom level.
  final double zoom;

  Offset get offset => Offset(offsetX, offsetY);

  CameraState copyWith({
    double? offsetX,
    double? offsetY,
    double? zoom,
  }) =>
      CameraState(
        offsetX: offsetX ?? this.offsetX,
        offsetY: offsetY ?? this.offsetY,
        zoom: zoom ?? this.zoom,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CameraState &&
          offsetX == other.offsetX &&
          offsetY == other.offsetY &&
          zoom == other.zoom;

  @override
  int get hashCode => Object.hash(offsetX, offsetY, zoom);
}
