import 'package:dino02/components/character.dart';
import 'package:dino02/components/ground.dart';
import 'package:dino02/components/jump_raycast_effect.dart';
import 'package:dino02/components/landing_dust.dart';
import 'package:dino02/components/player.dart';
import 'package:dino02/main.dart';
import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Distancia del centro del jugador a los pies usada por el polvo:
/// semialto de `Polygon.box(3, 5)` (`PlayerBody._bodyHalfHeight`).
const double feetOffset = 5.0;

void main() {
  testWidgets('el polvo de aterrizaje se coloca bajo los pies, no en el rayo', (
    WidgetTester tester,
  ) async {
    final game = MyGame();
    await tester.pumpWidget(
      GameWidget(game: game, overlayBuilderMap: MyGame.overlayBuilderMap),
    );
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

    final player = game.world.children.whereType<PlayerBody>().single;
    final platforms = game.world.children
        .whereType<GroundBody>()
        .where((g) => g.runtimeType == GroundBody)
        .toList();
    // Repisa del objeto 3 de map3.tmx (255.9, 201.3) y piso largo inferior
    // (objeto 2, y = 221.2), a ~20 m por debajo de la repisa.
    final ledge = platforms.singleWhere(
      (g) => (g.pos.x - 255.9).abs() < 0.1 && (g.pos.y - 201.3).abs() < 0.1,
    );
    final lowerFloor = platforms.singleWhere(
      (g) => (g.pos.y - 221.2).abs() < 0.1,
    );

    // El centro del jugador queda 0.2 m FUERA de la repisa (sobre el vacío),
    // pero su caja física se solapa con el borde izquierdo y aterriza ahí.
    // El rayo único del centro se pasa la repisa y golpea el piso inferior.
    player.movementType = MovementType.fall;
    player.body.isAwake = true;
    player.body.setTransform(
      Vector2(ledge.pos.x - 0.2, ledge.pos.y - 10.0),
      Rot.fromAngle(0),
    );
    player.body.linearVelocity = Vector2(0, 20);

    Vector2? lastAirRayHit;
    Vector2? feetAtLanding;
    for (var i = 0; i < 80; i++) {
      if (!player.onGround) {
        lastAirRayHit = game.world.children
            .whereType<JumpRaycastEffect>()
            .firstOrNull
            ?.hitPoint
            ?.clone();
      }
      game.update(1 / 60);
      await tester.pump(const Duration(milliseconds: 16));
      if (player.onGround) {
        feetAtLanding = Vector2(
          player.body.position.x,
          player.body.position.y + feetOffset,
        );
        break;
      }
    }

    expect(feetAtLanding, isNotNull);
    expect(lastAirRayHit, isNotNull);
    final landingFeet = feetAtLanding!;
    final rayHit = lastAirRayHit!;
    // Confirmamos el escenario que antes rompía el polvo: el rayo del centro
    // no vio la repisa y marcó el piso de abajo.
    expect(rayHit.y, greaterThan(lowerFloor.pos.y - 1.0));

    // world.add() monta LandingDustEffect en el siguiente frame.
    await tester.pump(const Duration(milliseconds: 16));
    final dust = game.world.children.whereType<LandingDustEffect>().single;
    expect(dust.position.x, closeTo(landingFeet.x, 0.5));
    expect(dust.position.y, closeTo(landingFeet.y, 0.5));
    // Los pies coinciden con la superficie de la repisa, no 2.5 m por encima.
    expect(dust.position.y, closeTo(ledge.pos.y, 0.5));
    // El polvo NO baja hasta el hit del raycast.
    expect(dust.position.y, lessThan(rayHit.y - 10.0));

    await tester.pumpWidget(const SizedBox());
  });
}
