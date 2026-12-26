import 'package:dino02/components/ground_shadow.dart';
import 'package:dino02/components/landing_dust.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('la sombra sigue al jugador y el polvo aparece al aterrizar', (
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
    // La sombra única se crea en onLoad(), cuando BodyComponent ya tiene `body`.
    expect(game.world.children.whereType<GroundShadowEffect>(), hasLength(1));

    // El jugador cae desde y=15 hasta el suelo (y≈25.3), así que el impacto
    // supera el umbral de velocidad y debe generar una nube de polvo.
    var landed = false;
    for (var i = 0; i < 80; i++) {
      game.update(1 / 60);
      await tester.pump(const Duration(milliseconds: 16));
      if (player.onGround) {
        landed = true;
        break;
      }
    }
    expect(landed, isTrue);

    // world.add() monta el componente en el siguiente frame.
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.world.children.whereType<LandingDustEffect>(), isNotEmpty);

    // Tras lifetime (0.45 s) el polvo se elimina solo, pero la sombra queda.
    for (var i = 0; i < 35; i++) {
      game.update(1 / 60);
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.world.children.whereType<LandingDustEffect>(), isEmpty);
    expect(game.world.children.whereType<GroundShadowEffect>(), hasLength(1));

    await tester.pumpWidget(const SizedBox());
  });
}
