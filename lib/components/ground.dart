import 'package:dino02/debug_config.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

class GroundBody extends BodyComponent {
  final Vector2 pos;
  final Vector2 size;

  GroundBody({required this.size, required this.pos}) : super() {
    // renderBody =false;
    renderBody = DebugConfig.showHitboxes;
  }

  @override
  Body createBody() {
    //*** BOX
    // final shape = Polygon.box(size.x, size.y);
    // final bodyDef =
    //     BodyDef(position: pos, type: BodyType.static, userData: this);

    //*** LINE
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
