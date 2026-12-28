import 'dart:async';

import 'package:dino02/components/character.dart';
import 'package:dino02/components/game_over_overlay.dart';
import 'package:dino02/components/ground.dart';
import 'package:dino02/components/player.dart';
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

    world.customFilterCallback = (shapeA, shapeB) {
      final userDataA = shapeA.body.userData;
      final userDataB = shapeB.body.userData;
      final isPlayerGround =
          (userDataA is PlayerBody && userDataB is GroundBody) ||
              (userDataA is GroundBody && userDataB is PlayerBody);

      if (isPlayerGround &&
          _playerBody.movementType == MovementType.jump &&
          _playerBody.body.linearVelocity.y < 0) {
        return false;
      }
      return true;
    };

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

  /// Reinicia la partida sin recargar el mapa: devuelve al jugador al inicio,
  /// restaura su estado y cierra el overlay de Game Over.
  void restartGame() {
    _playerBody.reset();
    overlays.remove(gameOverOverlay);
  }

  _tile() async {
    final tiledMap = await TiledComponent.load('map3.tmx', Vector2.all(32));

    final objGroup = tiledMap.tileMap.getLayer<ObjectGroup>('ground');

    for (var obj in objGroup!.objects) {
      //*** BOX
      // world.add(GroundBody(
      //     size: screenToWorld(Vector2(obj.width / 2, obj.height / 2)),
      //     pos: screenToWorld(
      //         Vector2(obj.x + (obj.width / 2), obj.y + (obj.height / 2)))));

      //*** LINE
      world.add(GroundBody(
          size: screenToWorld(Vector2(obj.width, obj.height)),
          pos: screenToWorld(Vector2(obj.x, obj.y))));
    }
    tiledMap.scale = Vector2.all(.1);
    world.add(tiledMap);
  }
}
