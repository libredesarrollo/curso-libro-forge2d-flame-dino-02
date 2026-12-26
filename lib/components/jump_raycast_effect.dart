import 'dart:ui';

import 'package:flame/components.dart';

/// Efecto visual que dibuja el rayo lanzado al saltar.
///
/// Se agrega directamente al `world`, por lo que [start], [end] y [hitPoint]
/// están en coordenadas del mundo físico (metros), no en píxeles de pantalla.
/// El jugador reutiliza un único componente y llama a [setRay] en cada frame
/// para que el haz lo siga en tiempo real; [pulse] guarda un eco tenue y
/// reinicia el anillo de impacto cada 0.2 s; [fadeOut] lo desvanece al aterrizar.
class JumpRaycastEffect extends PositionComponent {
  JumpRaycastEffect({
    required Vector2 start,
    required Vector2 end,
    Vector2? hitPoint,
    this.pulseInterval = 0.2,
    this.echoLifetime = 0.25,
    this.fadeDuration = 0.2,
  })  : start = start.clone(),
        end = end.clone(),
        hitPoint = hitPoint?.clone(),
        super(position: Vector2.zero(), anchor: Anchor.topLeft);

  /// Origen del rayo (centro del jugador) en el último frame.
  Vector2 start;

  /// Punto donde termina el haz: impacto detectado o longitud máxima del rayo.
  Vector2 end;

  /// Punto de impacto en el suelo/plataforma; `null` si el rayo no chocó.
  Vector2? hitPoint;

  /// Cada cuántos segundos se reinicia el pulso y se guarda un eco.
  final double pulseInterval;

  /// Cuánto tarda en desaparecer un eco.
  final double echoLifetime;

  /// Cuánto tarda en desvanecerse el haz al aterrizar.
  final double fadeDuration;

  /// Máximo de ecos visibles a la vez (para no saturar la pantalla).
  static const int maxEchos = 3;

  double _pulseElapsed = 0;
  bool _fading = false;
  double _fadeElapsed = 0;
  final List<_RayEcho> _echos = [];

  /// Actualiza la geometría del haz con el último raycast y cancela el fundido
  /// si el jugador volvió a saltar antes de que terminara.
  void setRay(Vector2 start, Vector2 end, Vector2? hitPoint) {
    this.start = start.clone();
    this.end = end.clone();
    this.hitPoint = hitPoint?.clone();
    _fading = false;
    _fadeElapsed = 0;
  }

  /// Reinicia el anillo de impacto y guarda un eco tenue del haz anterior.
  void pulse() {
    _echos.add(_RayEcho(
      start: start.clone(),
      end: end.clone(),
      hitPoint: hitPoint?.clone(),
    ));
    if (_echos.length > maxEchos) {
      _echos.removeAt(0);
    }
    _pulseElapsed = 0;
  }

  /// Empieza el desvanecimiento al aterrizar; el componente se borra solo.
  void fadeOut() => _fading = true;

  @override
  void update(double dt) {
    super.update(dt);

    _pulseElapsed += dt;
    for (var i = _echos.length - 1; i >= 0; i--) {
      _echos[i].elapsed += dt;
      if (_echos[i].elapsed >= echoLifetime) {
        _echos.removeAt(i);
      }
    }

    if (_fading) {
      _fadeElapsed += dt;
      if (_fadeElapsed >= fadeDuration) {
        removeFromParent();
      }
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // Ecos tenues de pulsos anteriores (estela tipo radar).
    for (final echo in _echos) {
      final echoAlpha = (1.0 - (echo.elapsed / echoLifetime).clamp(0.0, 1.0));
      final echoPaint = Paint()
        ..color = const Color(0xFF4DF3FF).withValues(alpha: echoAlpha * 0.18)
        ..strokeWidth = 0.06
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(echo.start.x, echo.start.y),
        Offset(echo.end.x, echo.end.y),
        echoPaint,
      );

      final echoImpact = echo.hitPoint;
      if (echoImpact != null) {
        final dotPaint = Paint()
          ..color = const Color(0xFFFFF176).withValues(alpha: echoAlpha * 0.2)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(
          Offset(echoImpact.x, echoImpact.y),
          0.15,
          dotPaint,
        );
      }
    }

    // Opacidad del haz vivo: fija mientras salta, decreciente al aterrizar.
    final fade = _fading
        ? 1.0 - (_fadeElapsed / fadeDuration).clamp(0.0, 1.0)
        : 1.0;
    if (fade <= 0) return;

    final beamPaint = Paint()
      ..color = const Color(0xFF4DF3FF).withValues(alpha: fade * 0.9)
      ..strokeWidth = 0.12
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(start.x, start.y), Offset(end.x, end.y), beamPaint);

    // Anillo de impacto: se expande y se apaga en cada pulso de 0.2 s.
    final impact = hitPoint;
    if (impact != null) {
      final t = (_pulseElapsed / pulseInterval).clamp(0.0, 1.0);
      final ringAlpha = (1.0 - t) * fade;
      final radius = 0.35 + (t * 0.35);
      final ringPaint = Paint()
        ..color = const Color(0xFFFFF176).withValues(alpha: ringAlpha)
        ..strokeWidth = 0.1
        ..style = PaintingStyle.stroke;
      final fillPaint = Paint()
        ..color = const Color(0xFFFFF176).withValues(alpha: ringAlpha * 0.25)
        ..style = PaintingStyle.fill;

      final center = Offset(impact.x, impact.y);
      canvas.drawCircle(center, radius, fillPaint);
      canvas.drawCircle(center, radius, ringPaint);
    }
  }
}

/// Copia de una posición del haz para dibujar la estela de pulsos anteriores.
class _RayEcho {
  _RayEcho({
    required this.start,
    required this.end,
    this.hitPoint,
  });

  final Vector2 start;
  final Vector2 end;
  final Vector2? hitPoint;
  double elapsed = 0;
}
