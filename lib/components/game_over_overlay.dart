import 'package:material_ui/material_ui.dart';

/// Pantalla de Game Over que se muestra al morir el jugador.
///
/// El fondo semitransparente deja ver la animación de muerte del personaje
/// detrás del texto. Se usa un [GestureDetector] en lugar de un botón con foco
/// para no robarle el teclado a Flame: así la tecla `R` sigue llegando a
/// `PlayerBody` y también reinicia la partida.
class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({super.key, required this.onRestart});

  /// Acción de reinicio, normalmente `MyGame.restartGame`.
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0x99000000),
      alignment: Alignment.center,
      child: GestureDetector(
        onTap: onRestart,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'GAME OVER',
              style: TextStyle(
                color: Color(0xFF4DF3FF),
                fontSize: 40,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Pulsa R o toca la pantalla para reiniciar',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}
