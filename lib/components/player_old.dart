// ESTE DOCUMENTO ES PARA REFERENCIA QUE TIENE LOS PROBLEMAS DE TIRONES EN EL PLAYER

import 'dart:async';

import 'package:dino02/components/ground.dart';
import 'package:dino02/components/jump_raycast_effect.dart';
import 'package:dino02/debug_config.dart';
import 'package:dino02/utils/ground_sensor_state.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:flame/components.dart';

import 'package:dino02/components/character.dart';
import 'package:dino02/utils/create_animation_by_limit.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

import 'package:flutter/services.dart';

class PlayerBody extends BodyComponent with KeyboardHandler, ContactCallbacks {
  // sprite
  late PlayerComponent playerComponent;

  final GroundSensorState _groundSensor = GroundSensorState();

  bool get onGround => _groundSensor.onGround;

  // bool _inGround = false;

  //*** mobility
  Vector2 _playerMove = Vector2.all(0);
  final double _playerNormalVelocity = 15.0;
  final double _playerNormalJump = -25.0;

  //*** double jump
  final double _timeToDoubleJump = .5;
  double _elapseTimeToDoubleJump = 0;
  bool _doubleJump = false;

  // impulse
  // final double _playerNormalImpulse = 2000.0;

  //*** dash / impulse (acotado para no disparar la velocidad)
  final double _dashMultiplier = 2.5;
  final double _dashDuration = 0.15;
  double _dashTimer = 0;

  //*** raycast de suelo en tiempo real mientras el jugador está en el aire
  static const double _raycastPulseInterval = 0.2;
  JumpRaycastEffect? _jumpRaycast;
  double _raycastPulseTimer = 0;

  // state
  MovementType movementType = MovementType.idle;

  PlayerBody();

  @override
  Future<void> onLoad() {
    // renderBody = false;
    renderBody = DebugConfig.showHitboxes;
    playerComponent = PlayerComponent();
    add(playerComponent);
    return super.onLoad();
  }

  @override
  Body createBody() {
    final position = Vector2.all(15);
    final shape = Polygon.box(3, 5);
    final bodyDef = BodyDef(
      position: position,
      type: BodyType.dynamic,
      userData: this,
      fixedRotation: true,
    );
    final shapeDef = ShapeDef(
      density: 1,
      material: SurfaceMaterial(friction: 0, restitution: 0),
      enableContactEvents: true,
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (keysPressed.isEmpty) {
      // if (_inGround) movementType = MovementType.idle;
      // _playerMove = Vector2.all(0);
      // body.linearVelocity = Vector2.all(0);
      _playerMove.x = 0;
      body.linearVelocity = Vector2(0, body.linearVelocity.y);
      print(_groundSensor.onGround);
      if (_groundSensor.onGround) {
        movementType = MovementType.idle;
      }
      playerComponent.setMode(movementType);
      return super.onKeyEvent(event, keysPressed);
    }

    // RIGHT
    if (keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
        keysPressed.contains(LogicalKeyboardKey.keyD)) {
      if (keysPressed.contains(LogicalKeyboardKey.shiftLeft)) {
        // RUN
        if (movementType != MovementType.jump &&
            movementType != MovementType.fall) {
          movementType = MovementType.runright;
        }

        _playerMove.x = _playerNormalVelocity * 3;
      } else {
        //WALK
        if (movementType != MovementType.jump &&
            movementType != MovementType.fall) {
          movementType = MovementType.walkingright;
        }
        _playerMove.x = _playerNormalVelocity;
      }
    }
    // LEFT
    if (keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
        keysPressed.contains(LogicalKeyboardKey.keyA)) {
      if (keysPressed.contains(LogicalKeyboardKey.shiftLeft)) {
        // RUN
        if (movementType != MovementType.jump &&
            movementType != MovementType.fall) {
          movementType = MovementType.runleft;
        }
        _playerMove.x = -_playerNormalVelocity * 3;
      } else {
        //WALK
        if (movementType != MovementType.jump &&
            movementType != MovementType.fall) {
          movementType = MovementType.walkingleft;
        }
        _playerMove.x = -_playerNormalVelocity;
      }
    }

    // JUMP / DOUBLE JUMP
    if ((keysPressed.contains(LogicalKeyboardKey.space) ||
            keysPressed.contains(LogicalKeyboardKey.arrowUp)) &&
        event is KeyDownEvent) {
      print(_groundSensor.onGround.toString());
      if (_groundSensor.onGround) {
        // salto simple
        movementType = MovementType.jump;
        _playerMove.y = _playerNormalJump;
        _doubleJump = false;
        _elapseTimeToDoubleJump = 0;
        // crea/actualiza el raycast visual hacia abajo al instante
        _updateJumpRaycast();
      } else if (_elapseTimeToDoubleJump >= _timeToDoubleJump && !_doubleJump) {
        // doble salto
        _doubleJump = true;
        movementType = MovementType.jump;
        _playerMove.y = _playerNormalJump;
        // también se activa en el doble salto
        _updateJumpRaycast();
      }
    }
    // if (keysPressed.contains((LogicalKeyboardKey.space))) {
    //   movementType = MovementType.jump;
    //   if (_inGround) {
    //     _playerMove.y = _playerNormalJump;
    //   } else if (_elapseTimeToDoubleJump >= _timeToDoubleJump && !_doubleJump) {
    //     // in the air
    //     // el usuario presiono la tecla para un doble salto
    //     // paso el tiempo en el cual se puede usar el doble salto
    //     // double jump active
    //     _doubleJump = true;
    //     _playerMove.y = _playerNormalJump;
    //   } else {
    //     // reset the jump
    //     _playerMove = Vector2.all(0);
    //   }
    // }

    // IMPULSE
    // DASH (KeyC)
    if (keysPressed.contains(LogicalKeyboardKey.keyC) &&
        event is KeyDownEvent &&
        _dashTimer <= 0) {
      final dir = _playerMove.x != 0
          ? _playerMove.x.sign
          : (playerComponent.right ? 1.0 : -1.0);
      _playerMove.x = dir * _playerNormalVelocity * _dashMultiplier;
      _dashTimer = _dashDuration;
    }
    // // // if (keysPressed.contains(LogicalKeyboardKey.keyC)) {
    // // //   _playerMove.x *= _playerNormalImpulse;
    // // // }

    playerComponent.setMode(movementType);
    return super.onKeyEvent(event, keysPressed);
  }

  @override
  void update(double dt) {
    if (_dashTimer > 0) {
      _dashTimer = (_dashTimer - dt).clamp(0, _dashDuration);
    }

    // Double jump timer
    if (!_groundSensor.onGround &&
        (movementType == MovementType.jump ||
            movementType == MovementType.fall)) {
      _elapseTimeToDoubleJump += dt;
    } else if (_groundSensor.onGround) {
      _elapseTimeToDoubleJump = 0;
      _doubleJump = false;
    }

    // Raycast en tiempo real: se recalcula cada frame para que el haz siga al
    // jugador, y cada 0.2 s se emite un pulso (eco tenue + anillo de impacto).
    if (!_groundSensor.onGround) {
      _updateJumpRaycast();
      _raycastPulseTimer += dt;
      if (_raycastPulseTimer >= _raycastPulseInterval) {
        _raycastPulseTimer -= _raycastPulseInterval;
        _jumpRaycast?.pulse();
      }
    } else if (_jumpRaycast != null) {
      // Al aterrizar el haz se desvanece en vez de cortarse de golpe.
      _jumpRaycast!.fadeOut();
      _jumpRaycast = null;
      _raycastPulseTimer = 0;
    }

    // Aplicar velocidad horizontal y salto puntual
    if (_playerMove.y != 0) {
      body.linearVelocity = Vector2(_playerMove.x, _playerMove.y);
      _playerMove.y = 0;
    } else if (_playerMove.x != 0 || _dashTimer > 0) {
      body.linearVelocity = Vector2(_playerMove.x, body.linearVelocity.y);
    }

    // Transición de estados verticales
    if (body.linearVelocity.y > 0.1 && movementType == MovementType.jump) {
      movementType = MovementType.fall;
      playerComponent.setMode(movementType);
    } else if (_groundSensor.onGround &&
        body.linearVelocity.y.abs() < 0.15 &&
        movementType == MovementType.fall) {
      movementType = MovementType.idle;
      playerComponent.setMode(movementType);
    }

    // // // // *** double jump
    // // // if (movementType == MovementType.jump ||
    // // //     movementType == MovementType.fall) {
    // // //   // if the player is in the air
    // // //   _elapseTimeToDoubleJump += dt;
    // // // } else {
    // // //   // reset the properties to double jump
    // // //   _elapseTimeToDoubleJump = 0;
    // // //   _doubleJump = false;
    // // // }

    // // // // *** linearVelocity
    // // // if (_playerMove != Vector2.all(0)) {
    // // //   if (body.linearVelocity.y.abs() > 0.1 && _playerMove.y == 0) {
    // // //     body.linearVelocity = Vector2(_playerMove.x, body.linearVelocity.y);
    // // //   } else {
    // // //     body.linearVelocity = _playerMove;
    // // //   }
    // // // }

    // // // // *** MovementType
    // // // if (body.linearVelocity.y > 0.1 && movementType == MovementType.jump) {
    // // //   movementType = MovementType.fall;
    // // //   playerComponent.setMode(movementType);
    // // // } else if (body.linearVelocity.y == 0 &&
    // // //     movementType == MovementType.fall) {
    // // //   // si el player esta en el aire, cayendo al entrar en contacto
    // // //   // con el piso, tiene velocidad cero, se coloca en reposo
    // // //   // si no queda con la animacion de saltando
    // // //   // if the player is in the air, falling upon contact
    // // //   // with the floor, it has zero speed, it is placed at rest
    // // //   // if it doesn't stay with the jumping animation
    // // //   movementType = MovementType.idle;

    // // //   movementType = MovementType.idle;
    // // //   playerComponent.setMode(movementType);
    // // // }
    // // // // print(movementType.toString());

    super.update(dt);
  }

  @override
  void onRemove() {
    // Si el jugador sale del mundo, el haz también debe desaparecer.
    _jumpRaycast?.fadeOut();
    _jumpRaycast = null;
    super.onRemove();
  }

  /// Lanza un raycast real hacia abajo desde el centro del jugador y actualiza
  /// el único efecto visual (haz hasta el suelo o hasta la distancia máxima).
  /// Se llama al saltar y en cada frame mientras está en el aire.
  /// Solo detecta: no modifica la física ni el sensor de contactos del salto.
  void _updateJumpRaycast() {
    // Origen en el CENTRO del cuerpo, no justo bajo los pies:
    // GroundBody es un Segment (sin grosor) y al estar apoyado el jugador la
    // base coincide con ese segmento. Si el rayo naciera por debajo de la base
    // (p. ej. upperBound.y + 0.1), cruzaría el suelo sin chocar y no lo detectaría.
    // Al nacer dentro del propio PlayerBody, el callback ignora el auto-impacto
    // (fraction=0, normal=[0,0]) y deja seguir el rayo hacia el suelo.
    // En este juego +Y es hacia abajo (gravedad = Vector2(0, 40)).
    final origin = body.position.clone();
    const maxDistance = 35.0; // 5 para salir del cuerpo + 30 por debajo de los pies
    // castRay recibe una traslación (longitud del rayo), no un punto final.
    final translation = Vector2(0, maxDistance);

    // -1 ignora el hit y continúa el rayo; 0 se detiene en el primer hit válido.
    RayHit? hit;
    world.castRay(origin, translation, (candidate) {
      if (candidate.shape.body.userData == this) {
        return -1; // ignorar el propio jugador
      }
      hit = candidate;
      return 0; // primer suelo/plataforma encontrado
    });

    // Log de depuración opcional: descomentar para ver a qué cuerpo golpeó
    // cada candidato (userData es PlayerBody o GroundBody en este proyecto).
    for (final candidate in world.castRayAll(origin, translation)) {
      final hitBody = candidate.shape.body;
      final owner = hitBody.userData;
      print(''
          'owner=${owner?.runtimeType}, '
          'name=${hitBody.name}, '
          'shape=${candidate.shape.type}, '
          'point=${candidate.point}, '
          'normal=${candidate.normal}, '
          'fraction=${candidate.fraction}, '
          'distancia=${candidate.fraction * maxDistance}, '
          'bodyPos=${hitBody.position}');
    }

    // Si no hay suelo a la distancia máxima, el haz termina igual en maxDistance.
    final end = hit?.point.clone() ?? (origin + translation);
    final effect = _jumpRaycast;
    if (effect == null) {
      // Primer frame del salto: se crea un único componente y pulsa al instante.
      _jumpRaycast = JumpRaycastEffect(
        start: origin.clone(),
        end: end,
        hitPoint: hit?.point.clone(),
      )..pulse();
      world.add(_jumpRaycast!);
    } else {
      // Frames siguientes: reutilizamos el mismo componente para que el haz
      // siga al jugador sin acumular efectos sueltos.
      effect.setRay(origin.clone(), end, hit?.point.clone());
    }
  }

  // *** contatcs

  @override
  void beginContact(Object other, Contact contact) {
    if (other is GroundBody) {
      final normal = contact.normal;
      var isFloor = true;

      if (normal != null) {
        // Ajusta el signo si este cuerpo quedó como bodyB en el contacto.
        final ny = contact.bodyA.userData == this ? normal.y : -normal.y;
        isFloor = ny <= -0.5 || ny >= 0.5;
      }

      if (isFloor) {
        _groundSensor.addContact();
      }
    }
    super.beginContact(other, contact);
    // print('beginContact other=${other.runtimeType} userDataA=${contact.bodyA.userData.runtimeType} userDataB=${contact.bodyB.userData.runtimeType}');
    // if (other is GroundBody) {
    //   final normalY = contact.normal!.y;
    //   // Solo cuenta como suelo si el contacto viene desde abajo del cuerpo
    //   // o si no hay normal disponible en el manifold.
    //   if (normalY >= -0.2 || normalY == 0) {
    //     _groundSensor.addContact();
    //   }
    // }
    // super.beginContact(other, contact);
  }

  // normalizado
  // // @override
  // // void beginContact(Object other, Contact contact) {
  // //   if (other is GroundBody) {
  // //     final normal = contact.normal;
  // //     var isFloor = true;

  // //     if (normal != null) {
  // //       // Normaliza el signo para que "hacia arriba" (en Y hacia abajo) sea negativo.
  // //       final ny = contact.bodyA.userData == this ? normal.y : -normal.y;
  // //       final isVerticalDominant = normal.y.abs() >= normal.x.abs();
  // //       isFloor = isVerticalDominant && ny <= -0.5;
  // //     }

  // //     if (isFloor) {
  // //       _groundSensor.addContact();
  // //     }
  // //   }
  // //   super.beginContact(other, contact);
  // // }

  @override
  void endContact(Object other, Contact contact) {
    if (other is GroundBody) {
      _groundSensor.removeContact();
    }
    super.endContact(other, contact);
  }
}

// //   @override
// //   void beginContact(Object other, Contact contact) {
// //     if (other is GroundBody) {
// //       _inGround = true;
// //     }
// //     super.beginContact(other, contact);
// //   }

// //   @override
// //   void endContact(Object other, Contact contact) {
// //     if (other is GroundBody) {
// //       _inGround = false;
// //     }
// //     super.endContact(other, contact);
// //   }
// // }

class PlayerComponent extends Character {
  PlayerComponent() : super() {
    anchor = Anchor.center;
    size = Vector2(spriteSheetWidth / 40, spriteSheetHeight / 40);
  }

  setMode(MovementType movementType) {
    switch (movementType) {
      case MovementType.idle:
        animation = idleAnimation;
        break;
      case MovementType.walkingleft:
        if (right) flipHorizontally();
        right = false;
        animation = walkAnimation;
        break;
      case MovementType.runleft:
        if (right) flipHorizontally();
        right = false;
        animation = runAnimation;
        break;
      case MovementType.walkingright:
        if (!right) flipHorizontally();
        right = true;
        animation = walkAnimation;
        break;
      case MovementType.runright:
        if (!right) flipHorizontally();
        right = true;
        animation = runAnimation;
        break;
      case MovementType.jump:
      case MovementType.fall:
        animation = jumpAnimation;
        break;
      case MovementType.dead:
        animation = deadAnimation;
        break;
    }
  }

  @override
  FutureOr<void> onLoad() async {
    final spriteImage = await Flame.images.load('dinofull.png');
    final spriteSheet = SpriteSheet(
        image: spriteImage,
        srcSize: Vector2(spriteSheetWidth, spriteSheetHeight));

    // init animation
    deadAnimation = spriteSheet.createAnimationByLimit(
        xInit: 0, yInit: 0, step: 8, sizeX: 5, stepTime: .08, loop: false);
    idleAnimation = spriteSheet.createAnimationByLimit(
        xInit: 1, yInit: 2, step: 10, sizeX: 5, stepTime: .08);
    jumpAnimation = spriteSheet.createAnimationByLimit(
        xInit: 3, yInit: 0, step: 12, sizeX: 5, stepTime: .08, loop: false);
    runAnimation = spriteSheet.createAnimationByLimit(
        xInit: 5, yInit: 0, step: 8, sizeX: 5, stepTime: .08);
    walkAnimation = spriteSheet.createAnimationByLimit(
        xInit: 6, yInit: 2, step: 10, sizeX: 5, stepTime: .08);
    // end animation

    animation = idleAnimation;

    return super.onLoad();
  }
}