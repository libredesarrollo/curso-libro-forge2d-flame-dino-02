import 'dart:async';

import 'package:dino02/components/ground.dart';
import 'package:dino02/components/ground_shadow.dart';
import 'package:dino02/components/jump_raycast_effect.dart';
import 'package:dino02/components/landing_dust.dart';
import 'package:dino02/components/step_dust.dart';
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

  //*** movimiento suave: el teclado se lee por frame en update(dt), no por evento
  // Guardamos las teclas pulsadas para que update(dt) sea la única fuente de verdad.
  final Set<LogicalKeyboardKey> _keysPressed = {};
  final double _walkSpeed = 15.0;
  final double _runSpeed = 45.0;
  // Tasas de cambio de velocidad (m/s²): definen qué tan rápido arranca y frena.
  final double _groundAcceleration = 90.0;
  final double _groundFriction = 120.0;
  // En el aire solo se permite girar o acelerar hasta _walkSpeed; el arrastre
  // es muy bajo para no frenar la inercia de un salto corriendo o tras un dash.
  final double _airAcceleration = 55.0;
  final double _airDrag = 10.0;

  //*** salto, coyote time, jump buffer y salto variable
  final double _playerNormalJump = -25.0;
  final double _doubleJumpVelocity = -22.0;
  // Coyote time: margen tras dejar el borde en el que todavía se puede saltar.
  final double _coyoteTime = 0.5;
  // Jump buffer: si pulsas salto justo antes de aterrizar, se ejecuta al tocar suelo.
  final double _jumpBufferTime = 0.12;
  // Margen mínimo anti-doble-disparo para el doble salto (sin esperar 0.5 s).
  static const double _doubleJumpMinDelay = 0.08;
  // Salto variable: solo se recorta el salto si todavía subimos más rápido que
  // 8 m/s (en este juego +Y es hacia abajo, por eso el valor es negativo).
  final double _variableJumpCutVelocity = -8.0;
  // Al soltar la tecla en ascenso, la velocidad vertical queda en este
  // porcentaje (45 %): pulsación corta = salto bajo, mantenida = salto alto.
  final double _variableJumpCutMultiplier = 0.45;
  // Cuenta atrás del coyote time: se recarga al tocar suelo y baja con dt en
  // el aire; mientras sea > 0 sigue permitido el salto normal tras un borde.
  double _coyoteTimer = 0;
  // Guarda la intención de saltar durante _jumpBufferTime; si aterrizamos
  // antes de que llegue a 0, el salto se ejecuta automáticamente.
  double _jumpBufferTimer = 0;
  // Tiempo total acumulado en el aire; junto a _doubleJumpMinDelay evita que
  // una sola pulsación cuente como salto normal y doble salto a la vez.
  double _airTime = 0;
  // Indica si ya se gastó el doble salto; se reinicia al volver al suelo.
  bool _doubleJumpUsed = false;

  //*** dash con cooldown (velocidad acotada para no disparar la física)
  // Velocidad horizontal punta del impulso (m/s), muy por encima de correr
  // pero acotada frente a la versión antigua (podía superar los 100 m/s).
  final double _dashSpeed = 60.0;
  // Duración del empujón; mientras _dashTimer > 0 no se aplica frenado ni
  // aceleración horizontal para no estorbar el dash.
  final double _dashDuration = 0.15;
  // Tiempo de recarga antes de poder volver a pulsar C.
  final double _dashCooldown = 0.5;
  // Cuenta atrás de la duración del dash en curso (0 = no hay dash activo).
  double _dashTimer = 0;
  // Cuenta atrás del cooldown tras el dash (0 = ya se puede usar de nuevo).
  double _dashCooldownTimer = 0;
  // Sentido del impulso (+1 derecha, -1 izquierda) fijado al iniciar el dash;
  // no cambia aunque sueltes la tecla de dirección a mitad del movimiento.
  double _dashDirection = 1;

  //*** raycast de suelo en tiempo real mientras el jugador está en el aire
  static const double _raycastPulseInterval = 0.2;
  JumpRaycastEffect? _jumpRaycast;
  double _raycastPulseTimer = 0;

  //*** retroalimentación visual: sombra proyectada y polvo al aterrizar
  // Polygon.box(3, 5) recibe SEMIEJES: el semialto es 5 m, así que la base del
  // cuerpo (los pies) está a body.position.y + 5, justo sobre el suelo.
  // Antes valía 2.5 (por confundir el semialto con la altura total) y el polvo
  // y la sombra aparecían 2.5 m por encima de los pies.
  static const double _bodyHalfHeight = 5.0;
  // Caída mínima (m/s) para que el aterrizaje levante polvo.
  static const double _landingDustMinVy = 8.0;
  // Distancia recorrida en el suelo entre dos motas de polvo de paso (m).
  // Al correr se alcanza antes en tiempo, así que aparecen con más frecuencia.
  static const double _stepDustDistance = 4.5;
  // Sombra única que sigue al jugador durante toda la partida.
  GroundShadowEffect? _shadow;
  // Estado del frame anterior y última velocidad de caída en el aire.
  bool _wasOnGround = false;
  double _lastAirVy = 0;
  // Acumulador de distancia para el polvo de caminar/correr.
  double _stepDustAccum = 0;

  //*** muerte y reinicio
  // Posición inicial (coincide con createBody()) y límite inferior del mapa
  // (70 tiles * 32 px * 0.1 = 224 m, más un margen) para detectar caídas.
  static const double _spawnX = 15.0;
  static const double _spawnY = 15.0;
  final Vector2 _spawnPosition = Vector2(_spawnX, _spawnY);
  static const double _deathY = 240.0;
  // Última posición apoyada: si el jugador cae al vacío, la animación de
  // muerte se reproduce aquí para que siga siendo visible en pantalla.
  final Vector2 _lastGroundedPosition = Vector2(_spawnX, _spawnY);
  // Indica si el jugador está muerto; bloquea teclado y física del jugador.
  bool isDead = false;
  // Avisos al juego para mostrar el Game Over y para reiniciar la partida.
  void Function()? onDeath;
  void Function()? onRestart;

  // state
  MovementType movementType = MovementType.idle;

  PlayerBody();

  @override
  Future<void> onLoad() async {
    // BodyComponent.onLoad() es el que crea `body` y asigna `world`, así que
    // hay que esperarlo antes de leer la posición del jugador.
    await super.onLoad();
    // renderBody = false;
    // El hitbox del cuerpo físico se muestra u oculta desde DebugConfig.
    renderBody = DebugConfig.showHitboxes;
    playerComponent = PlayerComponent();
    add(playerComponent);
    // La sombra se agrega al world (coordenadas en metros) y arranca en el suelo
    // bajo los pies del jugador, con prioridad negativa para ir detrás del sprite.
    _shadow = GroundShadowEffect()
      ..setGrounded(body.position.x, body.position.y + _bodyHalfHeight);
    world.add(_shadow!);
  }

  @override
  Body createBody() {
    final shape = Polygon.box(3, 5);
    final bodyDef = BodyDef(
      position: _spawnPosition.clone(),
      type: BodyType.dynamic,
      userData: this,
      fixedRotation: true,
    );
    final shapeDef = ShapeDef(
      density: 1,
      material: SurfaceMaterial(friction: 0, restitution: 0),
      enableContactEvents: true,
      // Los pinchos son sensores: Forge2D exige este flag también en la forma
      // visitante (el jugador) para entregar los eventos de sensor.
      enableSensorEvents: true,
    );

    return world.createBody(bodyDef)..createShape(shape, shapeDef);
  }

  /// Teclas de salto: Space, flecha arriba o W.
  static bool _isJumpKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.keyW;
  }

  /// -1 si no hay tecla horizontal o si se pulsan izquierda y derecha a la vez
  /// (así evitamos el conflicto de la vieja lógica donde siempre ganaba LEFT).
  double _horizontalDirection() {
    final left = _keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
        _keysPressed.contains(LogicalKeyboardKey.keyA);
    final right = _keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
        _keysPressed.contains(LogicalKeyboardKey.keyD);
    if (left == right) return 0;
    return right ? 1 : -1;
  }

  /// Correr con Shift izquierdo o derecho.
  bool get _isRunning => _keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
      _keysPressed.contains(LogicalKeyboardKey.shiftRight);

  /// Mueve [current] hacia [target] sin pasarse, limitando el paso a [maxDelta].
  /// Es la base de la aceleración y el frenado suaves.
  static double _moveTowards(double current, double target, double maxDelta) {
    final delta = target - current;
    if (delta.abs() <= maxDelta) return target;
    return current + delta.sign * maxDelta;
  }

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    // Muerto: único control permitido es R para reiniciar; las teclas de juego
    // se ignoran para no dejar impulsos ni intenciones acumuladas.
    if (isDead) {
      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyR) {
        onRestart?.call();
      }
      return true;
    }

    // Guardamos el estado completo del teclado; update(dt) lo consulta cada frame.
    _keysPressed
      ..clear()
      ..addAll(keysPressed);

    // Solo acciones puntuales: ignoramos el auto-repeat del sistema operativo.
    // El movimiento horizontal ya NO se decide aquí, sino en update(dt).
    // KeyDownEvent no incluye las repeticiones del SO: ésas llegan como
    // KeyRepeatEvent, así que ignorarlas es tan simple como filtrar por tipo.
    if (event is KeyDownEvent) {
      if (_isJumpKey(event.logicalKey)) {
        // Guardamos la intención de saltar; update(dt) la consume con
        // coyote time / jump buffer / doble salto según corresponda.

        /*
        Para qué sirve el buffer en la práctica
        Imagina que vas cayendo y pulsas Space 0.05 s antes de tocar el suelo:
        - Con _jumpBufferTimer: en ese frame _jumpBufferTimer = 0.12 y, como aún no hay suelo ni coyote, no se gasta el doble salto; 3 frames después aterrizas, el buffer aún vale 0.07 > 0, y dispara el salto normal inmediatamente.
        - Solo con _keysPressed: en el frame de la pulsación estás en el aire, así que o bien se consume el doble salto (perdiendo el salto normal y gastando el doble), o bien se ignora la pulsación y, si ya soltaste la tecla al aterrizar, no sale ningún salto.
        */

        _jumpBufferTimer = _jumpBufferTime;
      } else if (event.logicalKey == LogicalKeyboardKey.keyC) {
        _tryDash();
      }
    }

    // Salto variable: al soltar la tecla durante el ascenso cortamos parte de
    // la velocidad vertical para poder hacer saltos cortos y largos.
    if (event is KeyUpEvent && _isJumpKey(event.logicalKey)) {
      final vy = body.linearVelocity.y;
      if (vy < _variableJumpCutVelocity) {
        body.linearVelocity = Vector2(
          body.linearVelocity.x,
          vy * _variableJumpCutMultiplier,
        );
      }
    }

    return super.onKeyEvent(event, keysPressed);
  }

  /// Inicia el dash solo desde el suelo y si no está activo ni en recarga.
  /// En el aire no tiene sentido ganar velocidad de golpe: se preserva la
  /// inercia del salto o del propio dash iniciado antes de despegar.
  void _tryDash() {
    if (!_groundSensor.onGround || _dashTimer > 0 || _dashCooldownTimer > 0) {
      return;
    }
    final dir = _horizontalDirection();
    // Si no hay dirección pulsada, avanza hacia donde mira el personaje.
    _dashDirection = dir != 0 ? dir : (playerComponent.right ? 1.0 : -1.0);
    _dashTimer = _dashDuration;
    _dashCooldownTimer = _dashCooldown;
    // El impulso se aplica de golpe, pero al terminar el dash la velocidad
    // vuelve al objetivo suavemente en vez de cortarse en seco.
    body.linearVelocity = Vector2(
      _dashDirection * _dashSpeed,
      body.linearVelocity.y,
    );
  }

  /// Ejecuta un salto (normal, de coyote o doble) y activa el raycast visual.
  void _executeJump(double velocityY) {
    body.linearVelocity = Vector2(body.linearVelocity.x, velocityY);
    _jumpBufferTimer = 0;
    _coyoteTimer = 0;
    // Limpiamos el contador de contactos para que un contacto residual del
    // suelo no cancele el despegue en el mismo frame.
    _groundSensor.reset();
    movementType = MovementType.jump;
    playerComponent.setMode(movementType);
    _updateJumpRaycast();
  }

  @override
  void update(double dt) {
    if (isDead) {
      // Muerto: el cuerpo queda quieto y solo se actualiza el componente hijo
      // para que la animación de muerte avance hasta su último frame.
      body.linearVelocity = Vector2.zero();
      super.update(dt);
      return;
    }
    // Caída por debajo del mapa: dispara la muerte antes de cualquier control.
    if (body.position.y > _deathY) {
      die();
      super.update(dt);
      return;
    }

    //*** 1. Temporizadores de estado
    if (_dashTimer > 0) {
      _dashTimer = (_dashTimer - dt).clamp(0, _dashDuration);
    }
    if (_dashCooldownTimer > 0) {
      _dashCooldownTimer = (_dashCooldownTimer - dt).clamp(0, _dashCooldown);
    }
    if (_groundSensor.onGround) {
      // Guardamos la última posición segura por si luego caemos al vacío.
      _lastGroundedPosition.setFrom(body.position);
      // En suelo se recargan el coyote time y el doble salto.
      _coyoteTimer = _coyoteTime;
      _airTime = 0;
      _doubleJumpUsed = false;
    } else {

      // Resta el tiempo transcurrido en este frame (dt, por ejemplo 0.016 s a 60 FPS) 
      //al margen de coyote time.
      // evita que baje de 0 (o que supere el máximo). Cuando llega a 0, ya expiró la 
      //ventana para hacer el salto normal tras dejar el borde.
      _coyoteTimer = (_coyoteTimer - dt).clamp(0, _coyoteTime);

      // va contando cuanto tiempo lleva en el aire
      _airTime += dt;
    }
    if (_jumpBufferTimer > 0) {
      _jumpBufferTimer = (_jumpBufferTimer - dt).clamp(0, _jumpBufferTime);
    }

    //*** 2. Consumo del jump buffer
    if (_jumpBufferTimer > 0 && (_groundSensor.onGround || _coyoteTimer > 0)) {
      // SALTO normal o desde el coyote time (justo tras dejar un borde).
      _executeJump(_playerNormalJump);
      _doubleJumpUsed = false;
    } else if (_jumpBufferTimer > 0 &&
        !_doubleJumpUsed &&
        _airTime >= _doubleJumpMinDelay) {
      // DOBLE SALTO disponible casi de inmediato: solo un margen mínimo para
      // evitar que una sola pulsación dispare dos saltos seguidos.
      _doubleJumpUsed = true;
      _executeJump(_doubleJumpVelocity);
    }

    //*** 3. Velocidad horizontal suave
    // Durante el dash conservamos la velocidad impulsada; después decae suave.
    if (_dashTimer <= 0) {
      final dir = _horizontalDirection();
      // velocidad actual del cuerpo
      final vx = body.linearVelocity.x;
      double newVx = vx;

      if (_groundSensor.onGround) {
        // En el suelo Shift sí permite correr y se frena rápido al soltar.
        // velocidad que deberia de tener: caminando o corriendo
        final targetVx = dir * (_isRunning ? _runSpeed : _walkSpeed);
        final rate = dir != 0 ? _groundAcceleration : _groundFriction;
        newVx = _moveTowards(vx, targetVx, rate * dt);
        // se mueve en el aire (teclas de direcciones pulsadas en el aire)
      } else if (dir != 0) {
        /*
        Era el parámetro de la rama else if (dir != 0) dentro de update() (líneas 358–366), que permitía acelerar 
        o girar en el aire hasta _walkSpeed. 
        Conservar la inercia del salto corriendo y del dash, sin que el aire frene ni empuje.
         */
        // En el aire Shift no acelera: el objetivo máximo es _walkSpeed.
        // final targetVx = dir * _walkSpeed;
        // Solo ajustamos si vamos más despacio o si queremos girar; si ya
        // venimos más rápido en el mismo sentido conservamos el impulso,
        // evitando el freno al saltar corriendo o justo tras un dash.
        // if (dir * vx < 0 || vx.abs() < targetVx) {
        //  // newVx = _moveTowards(vx, targetVx, _airAcceleration * dt);
        // }
      } else {
        // Sin tecla en el aire: rozamiento muy leve, se mantiene la inercia.
        newVx = _moveTowards(vx, 0, _airDrag * dt);
      }

      body.linearVelocity = Vector2(newVx, body.linearVelocity.y);
    }

    //*** Polvo de pasos: se acumula la distancia real recorrida en el suelo y
    // cada _stepDustDistance metros se sueltan motas detrás de los pies. Al
    // caminar salen cada ~0.3 s y al correr mucho más seguido, sin depender de
    // eventos de teclado ni aparecer quieto o en el aire.
    final stepVx = body.linearVelocity.x;
    if (_groundSensor.onGround && stepVx.abs() > 1.0) {
      _stepDustAccum += stepVx.abs() * dt;
      if (_stepDustAccum >= _stepDustDistance) {
        _stepDustAccum -= _stepDustDistance;
        _spawnStepDust(stepVx.sign);
      }
    } else {
      // Al parar o despegar, dejamos medio paso para que arrancar suelte polvo pronto.
      _stepDustAccum = _stepDustDistance * 0.5;
    }

    //*** Aterrizaje: guardamos la velocidad de caída mientras estamos en el
    // aire y, en el frame en que pasamos a suelo, soltamos polvo si la caída
    // fue fuerte. El polvo se coloca fijo bajo los pies (ver _spawnLandingDust),
    // sin depender del punto de impacto del raycast.
    if (!_groundSensor.onGround) {
      _lastAirVy = body.linearVelocity.y;
    } else if (!_wasOnGround && _lastAirVy >= _landingDustMinVy) {
      _spawnLandingDust();
    }
    _wasOnGround = _groundSensor.onGround;

    //*** 4. Raycast en tiempo real: se recalcula cada frame para que el haz
    // siga al jugador, y cada 0.2 s se emite un pulso (eco tenue + anillo).
    if (!_groundSensor.onGround) {
      _updateJumpRaycast();
      _raycastPulseTimer += dt;
      if (_raycastPulseTimer >= _raycastPulseInterval) {
        _raycastPulseTimer -= _raycastPulseInterval;
        if (DebugConfig.showRaycast) {
          _jumpRaycast?.pulse();
        }
        _shadow?.pulse();
      }
    } else {
      // En suelo la sombra queda pegada a los pies, compacta y oscura.
      _shadow?.setGrounded(body.position.x, body.position.y + _bodyHalfHeight);
      if (_jumpRaycast != null) {
        // Al aterrizar el haz se desvanece en vez de cortarse de golpe.
        _jumpRaycast!.fadeOut();
        _jumpRaycast = null;
        _raycastPulseTimer = 0;
      }
    }

    //*** 5. Animación y dirección según el estado real del cuerpo
    _updateAnimation(_horizontalDirection());

    super.update(dt);
  }

  /// Elige la animación y el facing a partir de la velocidad y el contacto real,
  /// en vez de depender del orden en que lleguen los eventos de teclado.
  void _updateAnimation(double inputDir) {
    // El componente hijo puede cargar después del primer frame del cuerpo.
    if (playerComponent.animation == null) return;

    final vx = body.linearVelocity.x;
    final vy = body.linearVelocity.y;
    final speedX = vx.abs();

    // Actualizamos hacia dónde mira también en el aire (con la tecla pulsada,
    // o con la velocidad real si no hay tecla) para no aterrizar al revés.
    final facingDir = inputDir != 0 ? inputDir : (speedX > 0.5 ? vx.sign : 0);
    if (facingDir != 0) {
      playerComponent.setFacing(facingDir > 0);
    }

    MovementType next;
    if (!_groundSensor.onGround) {
      next = vy < 0 ? MovementType.jump : MovementType.fall;
    } else if (speedX > _walkSpeed * 1.25) {
      next = facingDir >= 0 ? MovementType.runright : MovementType.runleft;
    } else if (speedX > 0.4) {
      next =
          facingDir >= 0 ? MovementType.walkingright : MovementType.walkingleft;
    } else {
      next = MovementType.idle;
    }

    // Solo cambiamos la animación cuando el estado cambia: asignarla en cada
    // frame reiniciaría el ticker y produciría parpadeos.
    if (next != movementType) {
      movementType = next;
      playerComponent.setMode(movementType);
    }

    // Ajustamos la cadencia de los frames de caminar/correr según la velocidad.
    playerComponent.syncAnimationSpeed(speedX, _walkSpeed, _runSpeed);
  }

  /// Mata al jugador: congela el cuerpo, reproduce deadAnimation y avisa al
  /// juego para que muestre el Game Over. Lo llaman la caída fuera del mapa y
  /// futuros peligros (pinchos, enemigos...).
  void die() {
    if (isDead) return;
    isDead = true;
    // Limpiamos entradas y temporizadores para que no quede ninguna acción pendiente.
    _keysPressed.clear();
    _jumpBufferTimer = 0;
    _coyoteTimer = 0;
    _airTime = 0;
    _dashTimer = 0;
    _dashCooldownTimer = 0;
    body.linearVelocity = Vector2.zero();

    // Si la muerte fue por caer al vacío, volvemos a la última posición segura
    // (un metro por encima) para que la animación se vea en pantalla.
    // body.position devuelve una copia desde FFI: hay que usar setTransform().
    if (body.position.y > _deathY) {
      body.setTransform(
        Vector2(
          _lastGroundedPosition.x,
          _lastGroundedPosition.y - 1,
        ),
        Rot.fromAngle(0),
      );
    }

    _jumpRaycast?.fadeOut();
    _jumpRaycast = null;
    _shadow?.hide();
    movementType = MovementType.dead;
    playerComponent.playDead();
    onDeath?.call();
  }

  /// Devuelve al jugador al inicio y restaura su estado para volver a jugar
  /// sin recargar el mapa ni recrear los cuerpos físicos.
  void reset() {
    isDead = false;
    _keysPressed.clear();
    _jumpBufferTimer = 0;
    _coyoteTimer = _coyoteTime;
    _airTime = 0;
    _doubleJumpUsed = false;
    _dashTimer = 0;
    _dashCooldownTimer = 0;
    _raycastPulseTimer = 0;
    _wasOnGround = false;
    _lastAirVy = 0;
    _stepDustAccum = 0;
    _lastGroundedPosition.setFrom(_spawnPosition);

    body.setTransform(_spawnPosition.clone(), Rot.fromAngle(0));
    body.linearVelocity = Vector2.zero();
    // setTransform() no despierta un cuerpo dormido: sin esto, tras morir
    // apoyado en una plataforma el jugador podría quedar congelado al reiniciar.
    body.isAwake = true;
    _groundSensor.reset();
    _jumpRaycast?.fadeOut();
    _jumpRaycast = null;
    _shadow?.setGrounded(
      _spawnPosition.x,
      _spawnPosition.y + _bodyHalfHeight,
    );
    movementType = MovementType.idle;
    playerComponent.setMode(MovementType.idle);
  }

  @override
  void onRemove() {
    // Si el jugador sale del mundo, el haz y la sombra también deben desaparecer.
    _jumpRaycast?.fadeOut();
    _jumpRaycast = null;
    _shadow?.removeFromParent();
    _shadow = null;
    // Limpiamos el estado de teclado para no dejar teclas "pegadas" al reiniciar.
    _keysPressed.clear();
    super.onRemove();
  }

  /// Lanza un raycast real hacia abajo desde el centro del jugador y actualiza
  /// el haz hasta el suelo (o hasta la distancia máxima) y la sombra proyectada.
  /// Se llama al saltar y en cada frame mientras está en el aire.
  /// Solo detecta: no modifica la física ni el sensor de contactos del salto.
  void _updateJumpRaycast() {
    // Origen en el CENTRO del cuerpo, no justo bajo los pies:
    // Las plataformas one-way (GroundBody) son Segment sin grosor y al estar
    // apoyado el jugador la base coincide con ese segmento; los bloques
    // (SolidBody) son cajas. Si el rayo naciera por debajo de la base,
    // cruzaría el segmento sin chocar y no lo detectaría.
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

    // Log de depuración opcional: se activa con DebugConfig.showLogs para ver
    // a qué cuerpo golpeó cada candidato (PlayerBody, GroundBody o SolidBody).
    if (DebugConfig.showLogs) {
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
    }

    // Si no hay suelo a la distancia máxima, el haz termina igual en maxDistance.
    final end = hit?.point.clone() ?? (origin + translation);

    // La sombra usa el punto de impacto y la altura de los pies sobre el suelo.
    // Si el rayo no encontró plataforma, se apaga suavemente en vez de flotar.
    if (hit != null) {
      final heightAboveGround =
          (end.y - origin.y - _bodyHalfHeight).clamp(0.0, maxDistance);
      _shadow?.setFromRaycast(end, heightAboveGround);
    } else {
      _shadow?.hide();
    }

    // El haz visual solo se crea/actualiza si el flag de debug lo permite.
    // El cálculo del rayo y la sombra se mantienen siempre porque alimentan
    // la retroalimentación de aterrizaje.
    if (!DebugConfig.showRaycast) {
      if (_jumpRaycast != null) {
        _jumpRaycast!.fadeOut();
        _jumpRaycast = null;
      }
      return;
    }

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

  /// Suelta unas motas de polvo detrás de los pies al caminar o correr.
  /// [dir] es el sentido del movimiento, así que el polvo queda a contramarcha.
  void _spawnStepDust(double dir) {
    final foot = Vector2(
      body.position.x - dir * 1.0,
      body.position.y + _bodyHalfHeight,
    );
    world.add(StepDustEffect(foot, direction: dir, running: _isRunning));
  }

  /// Crea la nube de polvo al aterrizar, SIEMPRE fija bajo los pies del jugador
  /// y con intensidad proporcional a la velocidad de caída ([_lastAirVy]).
  ///
  /// === ANTES (variante con raycast, dejada comentada para poder comparar) ===
  /// Se colocaba el polvo en el último punto de impacto del rayo del salto:
  ///
  ///   final point = _jumpRaycast?.hitPoint?.clone() ??
  ///       Vector2(body.position.x, body.position.y + _bodyHalfHeight);
  ///
  /// ¿Por qué fallaba? _updateJumpRaycast() lanza un único rayo vertical desde
  /// el CENTRO del cuerpo (`origin = body.position.clone()`), y el cuerpo físico
  /// es ancho (`Polygon.box(3, 5)`, semiancho 3 m y semialto 5 m). Cuando
  /// aterrizamos en una esquina o en el borde de una plataforma, solo una parte
  /// del cuerpo está sobre el suelo: el centro cae en el vacío, el rayo se pasa
  /// la repisa y golpea un piso más abajo (o no golpea nada). Como
  /// `_jumpRaycast?.hitPoint` es el impacto del último frame en el aire, la nube
  /// de polvo aparecía por debajo de los pies («sale hacia abajo») en vez de en
  /// la superficie donde realmente aterrizó el personaje. Además, con
  /// `DebugConfig.showRaycast = false` no se crea `_jumpRaycast`, así que la
  /// posición del polvo dependía de un flag de depuración.
  ///
  /// === AHORA (fijo bajo los pies) ===
  /// Los pies están en `body.position.y + _bodyHalfHeight` (igual que en
  /// [_spawnStepDust], el polvo de pasos), con `_bodyHalfHeight = 5.0` porque
  /// `Polygon.box(3, 5)` recibe semiejes: la base de la caja está a 5 m del
  /// centro y coincide con la superficie del suelo al aterrizar. Antes esa
  /// constante era 2.5 (se tomó 5 como altura total), por lo que el polvo
  /// salía «un poco más abajo del medio» y no en los pies; corregirla también
  /// bajó la sombra y el polvo de pasos a la altura real del suelo.
  /// Es el punto real de contacto con el suelo al aterrizar: funciona en
  /// esquinas, bordes, plataformas estrechas y con el raycast visual activado
  /// o desactivado. El raycast sigue igual que antes (sale del centro), por lo
  /// que la sombra y el haz pueden seguir equivocándose en esquinas; si quieres
  /// experimentar con otra geometría, puedes lanzar rayos desde los extremos
  /// `body.position.x ± 3` (semiancho del `Polygon.box(3, 5)`) en
  /// _updateJumpRaycast(), pero para el polvo lo lógico es fijarlo a los pies.
  void _spawnLandingDust() {
    // Variante anterior (raycast): descomenta estas dos líneas y comenta la
    // siguiente si quieres volver a colocar el polvo en el hit del rayo.
    // final point = _jumpRaycast?.hitPoint?.clone() ??
    //     Vector2(body.position.x, body.position.y + _bodyHalfHeight);
    // Variante actual: polvo fijo bajo los pies, sin depender del raycast.
    final point = Vector2(
      body.position.x,
      body.position.y + _bodyHalfHeight,
    );
    final intensity = (_lastAirVy / 25.0).clamp(0.6, 1.6);
    world.add(LandingDustEffect(point, intensity: intensity));
  }

  // *** contatcs

  @override
  void beginContact(Object other, Contact contact) {
    // GroundBody incluye tanto plataformas one-way como SolidBody; el normal
    // vertical filtra los golpes laterales contra bloques y paredes.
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

  /// Reproduce la animación de muerte desde el primer frame. Al asignar
  /// `animation`, Flame crea un ticker nuevo; como `deadAnimation` no hace loop,
  /// se queda en el último fotograma al terminar.
  void playDead() {
    movementType = MovementType.dead;
    animation = deadAnimation;
  }

  /// Cambia el sentido del sprite solo cuando realmente cambia la dirección,
  /// evitando voltear el componente en cada frame.
  void setFacing(bool faceRight) {
    if (faceRight == right) return;
    flipHorizontally();
    right = faceRight;
  }

  /// Flame 1.38 no expone `speed` en SpriteAnimation, pero sí el setter
  /// `stepTime`: reducimos el tiempo por frame al aumentar la velocidad para que
  /// correr se vea claramente más rápido que caminar.
  void syncAnimationSpeed(double speedX, double walkSpeed, double runSpeed) {
    if (animation == null) return;
    if (animation != walkAnimation && animation != runAnimation) return;
    final base = animation == runAnimation ? runSpeed : walkSpeed;
    final factor = (speedX / base).clamp(0.35, 1.6);
    animation!.stepTime = 0.08 / factor;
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