import 'package:dino02/components/player.dart';
import 'package:dino02/debug_config.dart';
import 'package:flame_forge2d/flame_forge2d.dart';

/// Base común de los peligros del nivel.
///
/// Reutiliza el mismo mecanismo que el jugador ([ContactCallbacks]): al
/// asignar `userData` del cuerpo con `this`, Forge2D entrega a
/// [beginContact] los contactos del peligro. Si el otro cuerpo es
/// [PlayerBody], se llama a [PlayerBody.die], reutilizando la animación de
/// muerte y el overlay de Game Over sin duplicar lógica.
///
/// Cada peligro concreto define su forma física en `createBody()` y cómo
/// volver a su estado inicial en [resetHazard] para el reinicio de partida.
abstract class HazardBody extends BodyComponent with ContactCallbacks {
  HazardBody({required this.origin, required this.size}) : super(priority: 1) {
    // Los hitboxes de los peligros siguen el flag global de depuración.
    renderBody = DebugConfig.showHitboxes;
  }

  /// Esquina superior izquierda del peligro, en metros (coordenadas del mundo).
  /// Se llama `origin` para no sombrear `BodyComponent.position`, que devuelve
  /// la posición real del cuerpo físico.
  final Vector2 origin;

  /// Ancho y alto del peligro, en metros.
  final Vector2 size;

  /// Centro inicial de la caja/sensor; los cuerpos de Forge2D se colocan por
  /// su centro y `BodyComponent.center` ya está reservado por la librería.
  Vector2 get initialCenter => origin + size / 2;

  /// Restaura el peligro a su estado inicial al reiniciar la partida.
  void resetHazard();

  @override
  void beginContact(Object other, Contact contact) {
    if (other is PlayerBody) {
      onPlayerContact(other);
    }
    super.beginContact(other, contact);
  }

  /// Qué ocurre al tocar al jugador. Por defecto lo mata; queda abierto para
  /// futuros estados (por ejemplo, invencibilidad temporal).
  void onPlayerContact(PlayerBody player) => player.die();
}
