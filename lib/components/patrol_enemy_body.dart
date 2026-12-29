import 'dart:ui';

import 'package:dino02/components/hazard_body.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// Enemigo que patrulla horizontalmente entre [minX] y [maxX] (centro del
/// cuerpo, en metros) a velocidad constante.
///
/// Es un cuerpo `kinematic`: la gravedad no lo afecta y no lo empujan los
/// demás cuerpos, pero sí entra en contacto con el jugador y dispara
/// [HazardBody.beginContact]. En cada extremo invierte [direction] y se
/// reposiciona con `setTransform()`, porque `body.position` devuelve una copia
/// desde FFI.
class PatrolEnemyBody extends HazardBody {
  PatrolEnemyBody({
    required super.origin,
    required super.size,
    required this.minX,
    required this.maxX,
    this.speed = 6.0,
  });

  /// Límites del centro del cuerpo en el eje X (m).
  final double minX;
  final double maxX;

  /// Velocidad de patrulla (m/s).
  final double speed;

  /// Sentido actual: +1 hacia la derecha, -1 hacia la izquierda.
  int direction = 1;

  /// Altura inicial del centro: el enemigo solo se mueve en horizontal.
  late final double _centerY = initialCenter.y;

  @override
  Body createBody() {
    final shape = Polygon.box(size.x / 2, size.y / 2);
    final bodyDef = BodyDef(
      userData: this,
      position: initialCenter,
      type: BodyType.kinematic,
    );
    final shapeDef = ShapeDef(
      density: 0,
      enableContactEvents: true,
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (minX >= maxX) return;

    var nextX = body.position.x + direction * speed * dt;
    if (nextX >= maxX) {
      nextX = maxX;
      direction = -1;
    } else if (nextX <= minX) {
      nextX = minX;
      direction = 1;
    }
    body.setTransform(Vector2(nextX, _centerY), Rot.fromAngle(0));
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.x,
      height: size.y,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(0.6)),
      Paint()..color = const Color(0xFF9B2242),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(0.6)),
      Paint()
        ..color = const Color(0xFFFF6B8A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.15,
    );

    // Los ojos se desplazan hacia el sentido de la marcha para leer la dirección.
    final eyeShift = direction * size.x * 0.12;
    final eyePaint = Paint()..color = const Color(0xFF4DF3FF);
    for (final dy in [-size.y * 0.15, size.y * 0.15]) {
      canvas.drawCircle(Offset(eyeShift, dy), 0.35, eyePaint);
    }
  }

  @override
  void resetHazard() {
    direction = 1;
    body.linearVelocity = Vector2.zero();
    body.setTransform(initialCenter, Rot.fromAngle(0));
  }
}
