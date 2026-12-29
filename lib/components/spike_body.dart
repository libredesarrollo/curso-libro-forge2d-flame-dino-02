import 'dart:ui';

import 'package:dino02/components/hazard_body.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// Franja de pinchos estáticos: no empuja al jugador (es un sensor) pero lo
/// mata en cuanto lo toca, incluso si va saltando hacia arriba.
///
/// La física usa una caja sensor que cubre toda la franja, más sencilla y
/// predecible que una fila de triángulos; el dibujo de las puntas se hace en
/// [render] en coordenadas locales del cuerpo (el canvas ya está centrado en
/// `body.position`).
class SpikeBody extends HazardBody {
  SpikeBody({required super.origin, required super.size});

  @override
  Body createBody() {
    // Como se sobrescribe createBody(), Forge2D no activa los eventos
    // automáticamente: hay que pedirlos explícitamente en ShapeDef.
    final shape = Polygon.box(size.x / 2, size.y / 2);
    final bodyDef = BodyDef(
      userData: this,
      position: initialCenter,
      type: BodyType.static,
    );
    final shapeDef = ShapeDef(
      density: 0,
      isSensor: true,
      enableSensorEvents: true,
      enableContactEvents: true,
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final count = (size.x / 2).clamp(1, 12).round();
    final toothWidth = size.x / count;
    final left = -size.x / 2;
    final baseY = size.y / 2;
    final tipY = -size.y / 2;

    final fill = Paint()..color = const Color(0xFFFF4D6D);
    final edge = Paint()
      ..color = const Color(0xFFFFD2DC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.1;

    for (var i = 0; i < count; i++) {
      final x0 = left + i * toothWidth;
      final path = Path()
        ..moveTo(x0, baseY)
        ..lineTo(x0 + toothWidth / 2, tipY)
        ..lineTo(x0 + toothWidth, baseY)
        ..close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, edge);
    }
  }

  @override
  void resetHazard() {
    // Los pinchos son estáticos: no hay nada que restaurar.
  }
}
