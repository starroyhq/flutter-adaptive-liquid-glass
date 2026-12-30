part of 'window_geometry.dart';

/// The physical hinge status supplied by UIKit.
enum LiquidGlassHingeStatus { unknown, closed, partiallyOpen, fullyOpen }

/// An independent sensor reading. Use [LiquidGlassWindowGeometry] for layout.
@immutable
class LiquidGlassHingeState {
  const LiquidGlassHingeState({
    this.status = LiquidGlassHingeStatus.unknown,
    this.angleRadians,
  });

  final LiquidGlassHingeStatus status;
  final double? angleRadians;

  static LiquidGlassHingeState? _decode(Object? message) {
    if (message is! Map<Object?, Object?>) return null;
    final angle = message['angle'];
    return LiquidGlassHingeState(
      status: switch (message['status']) {
        'closed' => LiquidGlassHingeStatus.closed,
        'partiallyOpen' => LiquidGlassHingeStatus.partiallyOpen,
        'fullyOpen' => LiquidGlassHingeStatus.fullyOpen,
        _ => LiquidGlassHingeStatus.unknown,
      },
      angleRadians: angle is num && angle.isFinite ? angle.toDouble() : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassHingeState &&
      status == other.status &&
      angleRadians == other.angleRadians;

  @override
  int get hashCode => Object.hash(status, angleRadians);
}

/// Optional live hinge input, independent of the widget tree's layout.
abstract final class LiquidGlassHinge {
  /// Null before the first reading, on unsupported platforms and after the
  /// last listener detaches. Only listeners of this value see angle changes.
  static final ValueListenable<LiquidGlassHingeState?> listenable =
      _WindowEvents(
        const EventChannel('flutter_adaptive_liquid_glass/hinge'),
        LiquidGlassHingeState._decode,
      );
}
