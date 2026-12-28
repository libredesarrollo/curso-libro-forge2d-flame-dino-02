import 'package:dino02/debug_config.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// Plataforma delgada de un solo sentido (*one-way*): se puede subir a través
/// desde abajo, pero el jugador se apoya sobre ella al caer.
///
/// Su forma física es un [Segment] horizontal sobre el borde superior del
/// objeto de Tiled (`pos.y`), sin grosor. Los bloques altos y sólidos usan
/// [SolidBody], que hereda de esta clase pero cambia [isOneWay] y la forma.
class GroundBody extends BodyComponent {
  final Vector2 pos;
  final Vector2 size;

  GroundBody({required this.size, required this.pos}) : super() {
    renderBody = DebugConfig.showHitboxes;
  }

  /// Indica si el filtro de colisiones permite atravesar el cuerpo al subir.
  /// [SolidBody] lo sobrescribe a `false`.
  bool get isOneWay => true;

  @override
  Body createBody() {
    final shape = Segment(point1: pos, point2: Vector2(pos.x + size.x, pos.y));
    final bodyDef = BodyDef(
        userData: this, position: Vector2.zero(), type: BodyType.static);

    final shapeDef = ShapeDef(
      density: 0,
      material: SurfaceMaterial(friction: 0, restitution: 0),
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }
}
