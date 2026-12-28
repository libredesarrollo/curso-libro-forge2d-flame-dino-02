import 'package:flame/components.dart';

enum MovementType {
  walkingright,
  walkingleft,
  runright,
  runleft,
  idle,
  jump,
  fall,
  // Estado terminal: se reproduce deadAnimation y se bloquea el control.
  dead
}

class Character extends SpriteAnimationComponent {
  MovementType movementType = MovementType.idle;

  final double spriteSheetWidth = 680;
  final double spriteSheetHeight = 472;

  bool inGround = false;
  bool right = true;

  // Nullable hasta que onLoad() carga la hoja de sprites: así die() puede
  // ejecutarse incluso si la carga aún no terminó.
  SpriteAnimation? deadAnimation,
      idleAnimation,
      jumpAnimation,
      runAnimation,
      walkAnimation;
}
