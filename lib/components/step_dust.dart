import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// Pequeñas motas de polvo que levantan los pies al caminar o correr.
///
/// A diferencia de [LandingDustEffect], no tiene onda de impacto y es más
/// breve y discreta: se crea cada cierta distancia recorrida, se desplaza hacia
/// atrás del sentido de marcha y se elimina sola. [running] aumenta la cantidad
/// y la opacidad de las motas.
class StepDustEffect extends PositionComponent {
  StepDustEffect(
    Vector2 footPoint, {
    required this.direction,
    this.running = false,
    this.lifetime = 0.28,
  })  : _puffs = _buildPuffs(running),
        super(
          position: footPoint.clone(),
          anchor: Anchor.center,
          // Por encima del suelo y del sprite para que se vea al pasar.
          priority: 10,
        );

  /// Sentido de la marcha: +1 derecha, -1 izquierda. El polvo va al contrario.
  final double direction;

  /// Si el jugador corría al generar el paso (más motas y más marcadas).
  final bool running;

  /// Duración total en segundos antes de retirarse del `world`.
  final double lifetime;

  double _elapsed = 0;
  final List<_StepPuff> _puffs;

  /// Motas deterministas (sin `Random`). Cada tupla es
  /// (retraso, velocidad hacia atrás, altura del arco, radio).
  static List<_StepPuff> _buildPuffs(bool running) {
    const walkSpecs = <List<double>>[
      [0.0, 1.6, 0.35, 0.16],
      [0.04, 2.8, 0.5, 0.2],
    ];
    const runSpecs = <List<double>>[
      [0.0, 2.4, 0.45, 0.2],
      [0.03, 4.0, 0.75, 0.26],
      [0.06, 5.4, 0.55, 0.18],
      [0.02, 3.1, 0.9, 0.22],
    ];
    final specs = running ? runSpecs : walkSpecs;
    return [
      for (final s in specs)
        _StepPuff(
          delay: s[0],
          backSpeed: s[1],
          rise: s[2],
          radius: s[3],
        ),
    ];
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= lifetime) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final t = (_elapsed / lifetime).clamp(0.0, 1.0);
    final fade = 1.0 - t;
    if (fade <= 0) return;

    // Huella tenue sobre el suelo que se ensancha y se apaga rápido.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: (running ? 1.3 : 0.9) + t * 0.9,
        height: 0.18 + t * 0.14,
      ),
      Paint()
        ..color = const Color(0xFFF5E8D0).withValues(alpha: fade * 0.16),
    );

    // Cada mota sale retrasada un instante, se queda atrás del personaje,
    // sube un poco (en este juego +Y es hacia abajo) y se desvanece.
    final baseAlpha = running ? 0.4 : 0.26;
    for (final puff in _puffs) {
      final span = lifetime - puff.delay;
      final localT = ((_elapsed - puff.delay) / span).clamp(0.0, 1.0);
      if (localT <= 0) continue;
      final localFade = 1.0 - localT;
      final x = -direction * puff.backSpeed * localT;
      final y = -puff.rise * math.sin(math.pi * localT);
      final radius = puff.radius * (1.0 + localT * 0.8);
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()
          ..color =
              const Color(0xFFE6D2B5).withValues(alpha: localFade * baseAlpha),
      );
    }
  }
}

/// Datos de una mota individual de polvo de paso.
class _StepPuff {
  _StepPuff({
    required this.delay,
    required this.backSpeed,
    required this.rise,
    required this.radius,
  });

  final double delay;
  final double backSpeed;
  final double rise;
  final double radius;
}
