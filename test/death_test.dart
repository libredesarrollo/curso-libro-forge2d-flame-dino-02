import 'package:dino02/components/character.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Espera a que el juego y el jugador terminen de cargar.
Future<PlayerBody> _loadPlayer(WidgetTester tester, MyGame game) async {
  await tester.pumpWidget(
    GameWidget(game: game, overlayBuilderMap: MyGame.overlayBuilderMap),
  );
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 16));
    if (game.isLoaded &&
        game.world.children.whereType<PlayerBody>().isNotEmpty &&
        game.world.children.whereType<PlayerBody>().single.playerComponent
            .isLoaded) {
      break;
    }
  }
  return game.world.children.whereType<PlayerBody>().single;
}

void main() {
  testWidgets('caer fuera del mapa mata, muestra Game Over y R reinicia', (
    WidgetTester tester,
  ) async {
    final game = MyGame();
    final player = await _loadPlayer(tester, game);

    // Simulamos una caída por debajo del límite inferior del mapa.
    player.body.setTransform(Vector2(40, 250), Rot.fromAngle(0));
    game.update(1 / 60);
    await tester.pump(const Duration(milliseconds: 16));

    expect(player.isDead, isTrue);
    expect(player.movementType, MovementType.dead);
    expect(
      player.playerComponent.animation,
      equals(player.playerComponent.deadAnimation),
    );
    expect(game.overlays.isActive(MyGame.gameOverOverlay), isTrue);
    // Vuelve a una posición visible para que se vea la animación de muerte.
    expect(player.body.position.y, lessThan(240));

    // Muerto, las teclas de movimiento no deben acelerar al jugador.
    player.onKeyEvent(
      const KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.arrowRight,
        logicalKey: LogicalKeyboardKey.arrowRight,
        timeStamp: Duration.zero,
      ),
      {LogicalKeyboardKey.arrowRight},
    );
    game.update(1 / 60);
    expect(player.body.linearVelocity.x, equals(0));

    // R llama a onRestart → MyGame.restartGame().
    player.onKeyEvent(
      const KeyDownEvent(
        physicalKey: PhysicalKeyboardKey.keyR,
        logicalKey: LogicalKeyboardKey.keyR,
        timeStamp: Duration.zero,
      ),
      {LogicalKeyboardKey.keyR},
    );
    // Justo tras reiniciar está en idle; al siguiente frame cae y pasa a fall.
    expect(player.isDead, isFalse);
    expect(player.movementType, MovementType.idle);
    await tester.pump(const Duration(milliseconds: 16));

    expect(player.isDead, isFalse);
    expect(player.body.position.x, equals(15));
    expect(game.overlays.isActive(MyGame.gameOverOverlay), isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('die() es idempotente y reset() restaura el estado', (
    WidgetTester tester,
  ) async {
    final game = MyGame();
    final player = await _loadPlayer(tester, game);

    var deaths = 0;
    player.onDeath = () => deaths++;
    player.body.linearVelocity = Vector2(30, -10);

    player.die();
    player.die();
    expect(deaths, equals(1));
    expect(player.isDead, isTrue);
    expect(player.body.linearVelocity, equals(Vector2.zero()));

    player.reset();
    expect(player.isDead, isFalse);
    expect(player.movementType, MovementType.idle);
    expect(
      player.playerComponent.animation,
      equals(player.playerComponent.idleAnimation),
    );
    expect(player.body.position, equals(Vector2.all(15)));

    await tester.pumpWidget(const SizedBox());
  });
}
