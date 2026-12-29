import 'package:dino02/components/character.dart';
import 'package:dino02/components/falling_block_body.dart';
import 'package:dino02/components/hazard_body.dart';
import 'package:dino02/components/patrol_enemy_body.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/components/spike_body.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('pinchos, bloque que cae y enemigo que patrulla matan y se reinician', (
    WidgetTester tester,
  ) async {
    final game = MyGame();
    await tester.pumpWidget(
      GameWidget(game: game, overlayBuilderMap: MyGame.overlayBuilderMap),
    );
    // Esperamos a que el mapa, el jugador y los 7 peligros estén montados.
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      if (game.isLoaded &&
          game.world.children.whereType<PlayerBody>().isNotEmpty &&
          game.world.children.whereType<HazardBody>().length == 7) {
        break;
      }
    }

    final hazards = game.world.children.whereType<HazardBody>().toList();
    expect(hazards.length, equals(7));
    final spikes = hazards.whereType<SpikeBody>().toList();
    final blocks = hazards.whereType<FallingBlockBody>().toList();
    final patrols = hazards.whereType<PatrolEnemyBody>().toList();
    expect(spikes.length, equals(4));
    expect(blocks.length, equals(2));
    expect(patrols.length, equals(1));

    final player = game.world.children.whereType<PlayerBody>().single;

    // 1. Pincho sensor: al tocarlo, ContactCallbacks llama a player.die().
    final spike = spikes.first;
    player.body.isAwake = true;
    player.body.setTransform(spike.initialCenter.clone(), Rot.fromAngle(0));
    game.update(1 / 60);
    expect(player.isDead, isTrue);
    expect(player.movementType, MovementType.dead);
    expect(game.overlays.isActive(MyGame.gameOverOverlay), isTrue);

    // Reiniciamos para liberar al jugador antes de probar los otros peligros.
    game.restartGame();
    expect(player.isDead, isFalse);
    expect(game.overlays.isActive(MyGame.gameOverOverlay), isFalse);

    // 2. Bloque que cae: se activa al acercarse y cae por gravedad.
    final block = blocks.first;
    expect(block.triggered, isFalse);
    expect(block.body.gravityScale, equals(0));
    // Nos colocamos dentro del margen horizontal de activación, pero sin
    // solaparnos con el bloque para que no nos mate al caer: el jugador mide
    // 3 m de semiancho (+3.5 > 1.8 + 3) y el margen es 1.8 + 10 = 11.8.
    final triggerX = block.initialCenter.x + block.size.x / 2 + 3.5;
    player.body.isAwake = true;
    player.body.setTransform(
      Vector2(triggerX, block.initialCenter.y + 5),
      Rot.fromAngle(0),
    );
    game.update(1 / 60);
    expect(block.triggered, isTrue);
    expect(block.body.gravityScale, equals(1));
    for (var i = 0; i < 20; i++) {
      game.update(1 / 60);
    }
    expect(block.body.position.y, greaterThan(block.initialCenter.y));
    expect(player.isDead, isFalse);

    // resetHazard() devuelve el bloque a su centro y altura iniciales.
    block.resetHazard();
    expect(block.triggered, isFalse);
    expect(block.body.gravityScale, equals(0));
    expect(block.body.position, equals(block.initialCenter));

    // 3. Enemigo que patrulla: avanza en horizontal y rebota en los extremos.
    final patrol = patrols.single;
    final startY = patrol.initialCenter.y;
    for (var i = 0; i < 10; i++) {
      game.update(1 / 60);
    }
    expect(patrol.body.position.x, greaterThan(patrol.initialCenter.x));
    expect(patrol.body.position.y, equals(startY));

    for (var i = 0; i < 400 && patrol.direction == 1; i++) {
      game.update(1 / 20);
    }
    expect(patrol.direction, equals(-1));
    expect(patrol.body.position.x, lessThanOrEqualTo(patrol.maxX + 1e-6));

    for (var i = 0; i < 400 && patrol.direction == -1; i++) {
      game.update(1 / 20);
    }
    expect(patrol.direction, equals(1));
    expect(patrol.body.position.x, greaterThanOrEqualTo(patrol.minX - 1e-6));

    // Contacto con el enemigo: también pasa por HazardBody.beginContact.
    player.body.isAwake = true;
    player.body.setTransform(patrol.body.position.clone(), Rot.fromAngle(0));
    game.update(1 / 60);
    expect(player.isDead, isTrue);
    expect(game.overlays.isActive(MyGame.gameOverOverlay), isTrue);

    // 4. restartGame() restaura jugador y todos los peligros sin recargar mapa.
    game.restartGame();
    expect(player.isDead, isFalse);
    expect(player.body.position, equals(Vector2(15, 15)));
    expect(game.overlays.isActive(MyGame.gameOverOverlay), isFalse);
    expect(
      hazards.every((h) => h.body.position == h.initialCenter),
      isTrue,
    );
    expect(patrol.direction, equals(1));
    expect(blocks.every((b) => !b.triggered && b.body.gravityScale == 0), isTrue);

    await tester.pumpWidget(const SizedBox());
  });
}
