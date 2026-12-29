import 'dart:async';

import 'package:dino02/components/character.dart';
import 'package:dino02/components/falling_block_body.dart';
import 'package:dino02/components/game_over_overlay.dart';
import 'package:dino02/components/ground.dart';
import 'package:dino02/components/hazard_body.dart';
import 'package:dino02/components/patrol_enemy_body.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/components/solid_body.dart';
import 'package:dino02/components/spike_body.dart';
import 'package:dino02/debug_config.dart';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flame_tiled/flame_tiled.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(GameWidget(
    game: MyGame(),
    overlayBuilderMap: MyGame.overlayBuilderMap,
  ));
}

class MyGame extends Forge2DGame with HasKeyboardHandlerComponents {
  /// Nombre del overlay de Game Over y constructor del widget asociado.
  static const gameOverOverlay = 'gameOver';
  static final Map<String, OverlayWidgetBuilder<MyGame>> overlayBuilderMap = {
    gameOverOverlay: (context, game) =>
        GameOverOverlay(onRestart: game.restartGame),
  };

  late PlayerBody _playerBody;
  // Peligros activos del nivel, para restaurarlos al reiniciar la partida.
  final List<HazardBody> _hazards = [];

  MyGame() : super(gravity: Vector2(0, 40), metersToPixels: 10);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.topLeft;
    // camera.viewfinder.anchor = const Anchor(.2, .2);
    _playerBody = PlayerBody();
    _playerBody.onDeath = () => overlays.add(gameOverOverlay);
    _playerBody.onRestart = restartGame;

    world.add(_playerBody);

    await _tile();

    _playerBody.loaded.then((value) {
      _playerBody.playerComponent.loaded.then((value) {
        camera.follow(_playerBody);
        camera.viewfinder.anchor = Anchor.center;
      });
    });

    // Contador de FPS opcional, controlado desde DebugConfig.
    if (DebugConfig.showFps) {
      camera.viewport.add(FpsTextComponent(position: Vector2(10, 10)));
    }

    world.customFilterCallback = shouldCollide;

    // // world.customFilterCallback = (shapeA, shapeB) {
    // //   final userDataA = shapeA.body.userData;
    // //   final userDataB = shapeB.body.userData;
    // //   if (((userDataA is PlayerBody && userDataB is GroundBody) ||
    // //           (userDataA is GroundBody && userDataB is PlayerBody)) &&
    // //       _playerBody.movementType == MovementType.jump) {
    // //     return false;
    // //   }
    // //   return true;
    // // };
  }

  /// Filtro de colisiones consultado por Forge2D en cada par de formas.
  /// Solo ignora las plataformas *one-way* (`GroundBody.isOneWay == true`)
  /// mientras el jugador está subiendo (`movementType == jump` y `vy < 0`);
  /// los bloques sólidos (`SolidBody`) nunca se atraviesan.
  bool shouldCollide(Shape shapeA, Shape shapeB) {
    final userDataA = shapeA.body.userData;
    final userDataB = shapeB.body.userData;
    final other = userDataA is PlayerBody
        ? userDataB
        : (userDataB is PlayerBody ? userDataA : null);

    if (other is GroundBody &&
        other.isOneWay &&
        _playerBody.movementType == MovementType.jump &&
        _playerBody.body.linearVelocity.y < 0) {
      return false;
    }
    return true;
  }

  /// Reinicia la partida sin recargar el mapa: devuelve al jugador al inicio,
  /// restaura los peligros a su estado inicial y cierra el overlay de Game Over.
  void restartGame() {
    _playerBody.reset();
    for (final hazard in _hazards) {
      hazard.resetHazard();
    }
    overlays.remove(gameOverOverlay);
  }

  _tile() async {
    final tiledMap = await TiledComponent.load('map3.tmx', Vector2.all(32));

    final objGroup = tiledMap.tileMap.getLayer<ObjectGroup>('ground');

    for (var obj in objGroup!.objects) {
      final pos = screenToWorld(Vector2(obj.x, obj.y));
      final size = screenToWorld(Vector2(obj.width, obj.height));
      // Objetos anchos y delgados (≥80 px de ancho, ≤45 px de alto) son
      // plataformas one-way; el resto (bloques altos y escalones) son sólidos.
      if (obj.width >= 80 && obj.height <= 45) {
        world.add(GroundBody(size: size, pos: pos));
      } else {
        world.add(SolidBody(size: size, pos: pos));
      }
    }
    _hazardsFromTiled(tiledMap);

    tiledMap.scale = Vector2.all(.1);
    world.add(tiledMap);
  }

  /// Lee el grupo `hazards` del mapa ya cargado y crea un peligro según el
  /// `type`: `spike`, `falling_block` o `patrol`.
  void _hazardsFromTiled(TiledComponent tiledMap) {
    final objGroup = tiledMap.tileMap.getLayer<ObjectGroup>('hazards');

    for (final obj in objGroup!.objects) {
      final pos = screenToWorld(Vector2(obj.x, obj.y));
      final size = screenToWorld(Vector2(obj.width, obj.height));

      switch (obj.type) {
        case 'spike':
          _hazards.add(SpikeBody(origin: pos, size: size));
        case 'falling_block':
          _hazards.add(
            FallingBlockBody(
              origin: pos,
              size: size,
              player: _playerBody,
            ),
          );
        case 'patrol':
          // El rectángulo del objeto marca la ruta; el enemigo mide 32x32 px
          // y rebota entre los dos extremos de esa ruta.
          const enemySizePx = 32.0;
          final enemySize = screenToWorld(Vector2.all(enemySizePx));
          final half = enemySize.x / 2;
          final minX = pos.x + half;
          final maxX = pos.x + size.x - half;
          _hazards.add(
            PatrolEnemyBody(
              origin: pos,
              size: enemySize,
              minX: minX,
              maxX: maxX,
            ),
          );
      }
    }

    for (final hazard in _hazards) {
      world.add(hazard);
    }
  }
}
