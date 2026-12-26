/// Flags centrales de depuración para activar/desactivar ayudas visuales y logs
/// sin tener que editar la lógica del juego.
class DebugConfig {
  /// Dibuja los hitboxes/cuerpos físicos de los componentes.
  static bool showHitboxes = true;

  /// Muestra logs de depuración (por ejemplo, los hits del raycast).
  static bool showLogs = false;

  /// Muestra el rayo visual del salto y su punto de impacto.
  static bool showRaycast = true;

  /// Muestra el contador de FPS en pantalla.
  static bool showFps = false;
}