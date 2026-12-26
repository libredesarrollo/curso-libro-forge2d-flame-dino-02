import 'dart:ui' as ui;

import 'package:dino02/components/ground_shadow.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

/// Dibuja la sombra a [height] metros de altura en un canvas escalado como el
/// juego (10 px por metro) y muestrea tres puntos: el centro, un punto a 20 px
/// (fuera de la elipse cuando está alta) y el borde derecho de la elipse.
Future<(int centerAlpha, int edgeAlpha, int rimBlue)> _sampleShadow(
  double height,
) async {
  final shadow = GroundShadowEffect();
  shadow.setFromRaycast(Vector2(10, 20), height);
  // Con dt=1 el suavizado llega directamente al objetivo.
  shadow.update(1.0);

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.translate(50, 50);
  canvas.scale(10); // metersToPixels = 10, igual que en MyGame
  shadow.render(canvas);
  final image = await recorder.endRecording().toImage(100, 100);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  int channelAt(int x, int offset) => bytes!.getUint8((50 * 100 + x) * 4 + offset);
  final scale = 1.0 - (height.clamp(0.0, 18.0) / 18.0) * 0.65;
  final rimX = 50 + (4.6 * scale * 10 / 2).round();
  return (
    channelAt(50, 3),
    channelAt(70, 3),
    channelAt(rimX, 2), // canal azul del borde cian
  );
}

void main() {
  testWidgets('la sombra se hace más pequeña y tenue cuanto más alto se está', (
    WidgetTester tester,
  ) async {
    final low = await tester.runAsync(() => _sampleShadow(0));
    final high = await tester.runAsync(() => _sampleShadow(18));
    expect(low, isNotNull);
    expect(high, isNotNull);

    // Más tenue en alto: el alfa central baja de ~0.55 a ~0.14.
    expect(low!.$1, greaterThan(high!.$1));
    // Más pequeña en alto: a 20 px del centro ya no llega la elipse.
    expect(low.$2, greaterThan(0));
    expect(high.$2, equals(0));
    // El borde cian la hace visible incluso sobre el fondo negro.
    expect(low.$3, greaterThan(20));
    expect(high.$3, greaterThan(10));
  });
}
