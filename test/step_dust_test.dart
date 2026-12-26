import 'package:dino02/components/player.dart';
import 'package:dino02/components/step_dust.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('al correr en el suelo aparecen motas de polvo de paso', (
    WidgetTester tester,
  ) async {
    final game = MyGame();
    await tester.pumpWidget(GameWidget(game: game));

    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      if (game.isLoaded &&
          game.world.children.whereType<PlayerBody>().isNotEmpty) {
        break;
      }
    }

    final player = game.world.children.whereType<PlayerBody>().single;
    // Primero dejamos caer al jugador hasta apoyarlo en el suelo.
    for (var i = 0; i < 80; i++) {
      game.update(1 / 60);
      await tester.pump(const Duration(milliseconds: 16));
      if (player.onGround) break;
    }
    expect(player.onGround, isTrue);

    // Impulso horizontal fuerte: la distancia recorrida supera el umbral de
    // 4.5 m y debe soltar polvo detrás de los pies.
    for (var i = 0; i < 12; i++) {
      // body.linearVelocity devuelve una copia: hay que reasignar el Vector2.
      if (i == 0) {
        player.body.linearVelocity = Vector2(45, player.body.linearVelocity.y);
      }
      game.update(1 / 60);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.world.children.whereType<StepDustEffect>(), isNotEmpty);

    // Al detenerse, las motas se apagan solas y no salen más.
    for (var i = 0; i < 30; i++) {
      player.body.linearVelocity = Vector2(0, player.body.linearVelocity.y);
      game.update(1 / 60);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.world.children.whereType<StepDustEffect>(), isEmpty);

    await tester.pumpWidget(const SizedBox());
  });
}
