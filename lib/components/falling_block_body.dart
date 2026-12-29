import 'dart:ui';

import 'package:dino02/components/hazard_body.dart';
import 'package:dino02/components/player.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// Bloque que se queda suspendido hasta que el jugador se acerca y entonces
/// cae por gravedad. Tanto el bloque en reposo como el que ya cae matan al
/// jugador al tocarlo, porque el contacto se resuelve con [HazardBody].
///
/// Se crea con `gravityScale = 0` y `isAwake = false` para que no se mueva
/// antes de tiempo; al dispararse se activa la gravedad del cuerpo y se
/// despierta. Como `body.position` devuelve una copia desde FFI, el reinicio
/// usa `setTransform()` para devolverlo a su centro inicial.
class FallingBlockBody extends HazardBody {
  FallingBlockBody({
    required super.origin,
    required super.size,
    required this.player,
    this.triggerHorizontal = 10.0,
    this.triggerDistance = 16.0,
  });

  /// Jugador que activa la caída al acercarse.
  final PlayerBody player;

  /// Margen horizontal de activación además del semiancho del bloque (m).
  final double triggerHorizontal;

  /// Distancia vertical máxima (hacia abajo) a la que se dispara (m).
  final double triggerDistance;

  /// Indica si el bloque ya empezó a caer.
  bool triggered = false;

  @override
  Body createBody() {
    final shape = Polygon.box(size.x / 2, size.y / 2);
    final bodyDef = BodyDef(
      userData: this,
      position: initialCenter,
      type: BodyType.dynamic,
      fixedRotation: true,
      gravityScale: 0,
      isAwake: false,
    );
    final shapeDef = ShapeDef(
      density: 3,
      material: SurfaceMaterial(friction: 0.6, restitution: 0),
      enableContactEvents: true,
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (triggered || player.isDead) return;

    final dx = (player.body.position.x - body.position.x).abs();
    final dy = player.body.position.y - body.position.y;
    // El jugador debe estar cerca en X y a la altura o debajo del bloque
    // (dy > -2 permite disparar justo cuando pasa por arriba).
    if (dx < size.x / 2 + triggerHorizontal &&
        dy > -2 &&
        dy < triggerDistance) {
      triggered = true;
      body.gravityScale = 1;
      body.isAwake = true;
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.x,
      height: size.y,
    );
    canvas.drawRect(
      rect,
      Paint()..color = const Color(0xFFB43A4F),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = const Color(0xFFFFB86B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.15,
    );
    // Una raya diagonal avisa de que el bloque va a caer.
    canvas.drawLine(
      Offset(-size.x / 2, size.y / 2),
      Offset(size.x / 2, -size.y / 2),
      Paint()
        ..color = const Color(0xFFFFD2DC)
        ..strokeWidth = 0.2,
    );
  }

  @override
  void resetHazard() {
    triggered = false;
    body.gravityScale = 0;
    body.linearVelocity = Vector2.zero();
    body.isAwake = false;
    body.setTransform(initialCenter, Rot.fromAngle(0));
  }
}
