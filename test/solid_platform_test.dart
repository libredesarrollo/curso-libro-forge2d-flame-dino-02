import 'package:dino02/components/character.dart';
import 'package:dino02/components/ground.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/components/solid_body.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('plataformas one-way, bloques sólidos y filtro de colisiones', (
    WidgetTester tester,
  ) async {
    final game = MyGame();
    await tester.pumpWidget(GameWidget(game: game));
    // Esperamos a que el mapa y los 92 cuerpos del grupo `ground` estén montados.
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      if (game.isLoaded &&
          game.world.children.whereType<PlayerBody>().isNotEmpty &&
          game.world.children.whereType<GroundBody>().length == 92) {
        break;
      }
    }
    expect(game.world.children.whereType<GroundBody>().length, equals(92));

    // SolidBody hereda de GroundBody; filtramos por runtimeType para separar
    // las plataformas one-way puras de los bloques sólidos.
    final platforms = game.world.children
        .whereType<GroundBody>()
        .where((c) => c.runtimeType == GroundBody)
        .toList();
    final solids = game.world.children.whereType<SolidBody>().toList();
    // 33 plataformas delgadas y 59 bloques sólidos en map3.tmx.
    expect(platforms.length, equals(33));
    expect(solids.length, equals(59));
    expect(platforms.every((p) => p.isOneWay), isTrue);
    expect(solids.every((s) => !s.isOneWay), isTrue);

    final player = game.world.children.whereType<PlayerBody>().single;
    final playerShape = player.body.shapes.first;
    final platformShape = platforms.first.body.shapes.first;
    final solidShape = solids.first.body.shapes.first;

    // Subiendo: la plataforma one-way se ignora, el bloque sólido no.
    player.movementType = MovementType.jump;
    player.body.linearVelocity = Vector2(0, -20);
    expect(game.shouldCollide(playerShape, platformShape), isFalse);
    expect(game.shouldCollide(platformShape, playerShape), isFalse);
    expect(game.shouldCollide(playerShape, solidShape), isTrue);
    expect(game.shouldCollide(solidShape, playerShape), isTrue);

    // En suelo o cayendo: todo colisiona.
    player.movementType = MovementType.fall;
    expect(game.shouldCollide(playerShape, platformShape), isTrue);
    player.movementType = MovementType.idle;
    player.body.linearVelocity = Vector2(0, -20);
    expect(game.shouldCollide(playerShape, platformShape), isTrue);

    // Un bloque sólido detiene el movimiento horizontal del jugador.
    // Objeto 51 del mapa, cerca del inicio.
    final wall = solids.firstWhere(
      (b) => b.pos.x > 10 && b.pos.x < 16 && b.pos.y > 20,
    );
    player.body.setTransform(
      Vector2(wall.pos.x - 4, wall.pos.y + wall.size.y / 2),
      Rot.fromAngle(0),
    );
    player.movementType = MovementType.runright;
    for (var i = 0; i < 40; i++) {
      player.body.linearVelocity = Vector2(30, player.body.linearVelocity.y);
      game.update(1 / 60);
    }
    // El borde izquierdo del bloque está en wall.pos.x y el jugador mide
    // 3 m de ancho (semiancho 1.5), así que no debe cruzarlo.
    expect(player.body.position.x, lessThan(wall.pos.x + 0.1));
    expect(player.body.position.x, greaterThan(wall.pos.x - 4));

    await tester.pumpWidget(const SizedBox());
  });
}
