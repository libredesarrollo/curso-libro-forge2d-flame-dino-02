import 'package:dino02/components/ground.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// Bloque sólido del mapa (piso, columnas y bloques verticales).
///
/// Hereda de [GroundBody] para que el sensor de suelo
/// (`PlayerBody.beginContact` / `endContact`) lo reconozca igual que una
/// plataforma, pero **no** es *one-way*: nunca se puede atravesar, ni subiendo
/// ni de lado. Su forma es una caja con semiejes `size / 2` centrada en
/// `pos + size / 2`, de modo que la tapa superior sigue exactamente en `pos.y`.
class SolidBody extends GroundBody {
  SolidBody({required super.size, required super.pos});

  @override
  bool get isOneWay => false;

  @override
  Body createBody() {
    // Polygon.box recibe SEMIEJES, no ancho/alto completos.
    final shape = Polygon.box(size.x / 2, size.y / 2);
    final bodyDef = BodyDef(
      userData: this,
      position: pos + size / 2,
      type: BodyType.static,
    );
    final shapeDef = ShapeDef(
      density: 0,
      material: SurfaceMaterial(friction: 0, restitution: 0),
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }
}
