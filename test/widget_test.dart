import 'package:dino02/components/character.dart';
import 'package:dino02/components/ground.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('MyGame loads and PlayerBody physics and contacts work', (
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
          game.world.children.whereType<PlayerBody>().isNotEmpty &&
          game.world.children.whereType<GroundBody>().isNotEmpty) {
        break;
      }
    }

    expect(game.isLoaded, isTrue);

    final player = game.world.children.whereType<PlayerBody>().single;
    final grounds = game.world.children.whereType<GroundBody>().toList();
    expect(grounds, isNotEmpty);
    expect(player.body.isValid, isTrue);
    expect(grounds.first.body.isValid, isTrue);

    // Step simulation and verify gravity moves the dynamic player body.
    final initialY = player.body.position.y;
    for (var i = 0; i < 10; i++) {
      game.update(1 / 60);
    }
    expect(player.body.position.y, greaterThan(initialY));
    expect(player.movementType, MovementType.idle);

    // Verify contact callbacks fire when a GroundBody is right beneath the player.
    var contacted = false;
    player.onBeginContact = (other, contact) {
      if (other is GroundBody) {
        contacted = true;
      }
    };

    final platform = GroundBody(
      pos: Vector2(player.body.position.x - 10, player.body.position.y + 6),
      size: Vector2(20, 1),
    );
    await game.world.add(platform);
    await tester.pump(const Duration(milliseconds: 16));

    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    expect(contacted, isTrue);

    await tester.pumpWidget(const SizedBox());
  });
}
