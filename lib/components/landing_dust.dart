import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// Pequeña nube de polvo que aparece al aterrizar y se borra sola.
///
/// Se crea en el punto de impacto del suelo (coordenadas del `world`, en
/// metros), reparte varias motas a izquierda y derecha con un arco corto hacia
/// arriba y dibuja además una onda elíptica sobre la superficie. [intensity]
/// escala el tamaño y el alcance según la velocidad de caída.
class LandingDustEffect extends PositionComponent {
  LandingDustEffect(
    Vector2 landingPoint, {
    this.intensity = 1.0,
    this.lifetime = 0.45,
  })  : _puffs = _buildPuffs(),
        super(
          position: landingPoint.clone(),
          anchor: Anchor.center,
          // Por encima del suelo y del sprite para que el polvo se vea al caer.
          priority: 10,
        );

  /// Escala del efecto según la fuerza del aterrizaje.
  final double intensity;

  /// Duración total en segundos antes de eliminarse del `world`.
  final double lifetime;

  double _elapsed = 0;
  final List<_DustPuff> _puffs;

  /// Motas deterministas (sin `Random`) para que el efecto sea reproducible.
  /// Cada tupla es (sentido X, velocidad horizontal, altura del arco, radio).
  static List<_DustPuff> _buildPuffs() {
    const specs = <List<double>>[
      [-1, 3.2, 0.5, 0.28],
      [-1, 5.4, 0.9, 0.36],
      [-1, 7.6, 0.55, 0.24],
      [-1, 2.0, 1.1, 0.22],
      [1, 2.0, 1.1, 0.22],
      [1, 7.6, 0.55, 0.24],
      [1, 5.4, 0.9, 0.36],
      [1, 3.2, 0.5, 0.28],
    ];
    return [
      for (final s in specs)
        _DustPuff(
          dirX: s[0],
          speedX: s[1],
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

    // Onda que se ensancha sobre el suelo justo al recibir el impacto.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: (2.4 + t * 4.0) * intensity,
        height: (0.35 + t * 0.5) * intensity,
      ),
      Paint()
        ..color = const Color(0xFFF5E8D0).withValues(alpha: fade * 0.22),
    );

    // Cada mota se separa del centro, sube un poco y se desvanece.
    final dustPaint = Paint()
      ..color = const Color(0xFFE6D2B5).withValues(alpha: fade * 0.42);
    for (final puff in _puffs) {
      final x = puff.dirX * puff.speedX * intensity * t;
      // En este juego +Y es hacia abajo, por eso el arco usa Y negativo.
      final y = -puff.rise * intensity * math.sin(math.pi * t);
      final radius = puff.radius * intensity * (1.0 + t * 1.1);
      canvas.drawCircle(Offset(x, y), radius, dustPaint);
    }
  }
}

/// Datos de una mota individual de polvo.
class _DustPuff {
  _DustPuff({
    required this.dirX,
    required this.speedX,
    required this.rise,
    required this.radius,
  });

  final double dirX;
  final double speedX;
  final double rise;
  final double radius;
}
