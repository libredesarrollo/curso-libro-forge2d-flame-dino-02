import 'dart:ui';

import 'package:flame/components.dart';

/// Efecto visual que dibuja el rayo lanzado al saltar.
///
/// Se agrega directamente al `world`, por lo que [start], [end] y [hitPoint]
/// están en coordenadas del mundo físico (metros), no en píxeles de pantalla.
/// Se elimina solo cuando termina su duración.
class JumpRaycastEffect extends PositionComponent {
  JumpRaycastEffect({
    required this.start,
    required this.end,
    this.hitPoint,
    this.lifetime = 0.35,
  }) : super(position: Vector2.zero(), anchor: Anchor.topLeft);

  /// Origen del rayo (pies del jugador).
  final Vector2 start;

  /// Punto donde termina el haz: impacto detectado o longitud máxima del rayo.
  final Vector2 end;

  /// Punto de impacto en el suelo/plataforma; `null` si el rayo no chocó.
  final Vector2? hitPoint;

  /// Duración del efecto en segundos antes de desaparecer.
  final double lifetime;

  double _elapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    // Al cumplir la duración, el componente se quita del world automáticamente.
    if (_elapsed >= lifetime) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // Progreso [0..1] y opacidad inversa para el fundido del efecto.
    final t = (_elapsed / lifetime).clamp(0.0, 1.0);
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    if (alpha <= 0) return;

    // Haz del raycast (color cian, grosor en unidades del mundo).
    final beamPaint = Paint()
      ..color = const Color(0xFF4DF3FF).withValues(alpha: alpha * 0.9)
      ..strokeWidth = 0.12
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(start.x, start.y), Offset(end.x, end.y), beamPaint);

    // Si hubo impacto, dibujamos un anillo que se expande en el punto de choque.
    final impact = hitPoint;
    if (impact != null) {
      final radius = 0.35 + (t * 0.35);
      final ringPaint = Paint()
        ..color = const Color(0xFFFFF176).withValues(alpha: alpha)
        ..strokeWidth = 0.1
        ..style = PaintingStyle.stroke;
      final fillPaint = Paint()
        ..color = const Color(0xFFFFF176).withValues(alpha: alpha * 0.25)
        ..style = PaintingStyle.fill;

      final center = Offset(impact.x, impact.y);
      canvas.drawCircle(center, radius, fillPaint);
      canvas.drawCircle(center, radius, ringPaint);
    }
  }
}
