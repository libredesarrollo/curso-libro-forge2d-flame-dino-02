# Ideas y mejoras para el juego (referencia)

Documento de trabajo con ideas surgidas de revisar el proyecto actual:
`lib/main.dart`, `lib/components/player.dart`, `lib/components/ground.dart`,
`lib/components/jump_raycast_effect.dart`, `lib/debug_config.dart` y
`assets/tiles/map3.tmx` (mapa de 90x70 tiles, con un piso largo abajo y 92
objetos de suelo, varios de ellos bloques verticales de 61–96 px).

Ordenado por impacto y facilidad de implementación.

---

## 1. Correcciones y mejoras del código actual

### `GroundBody` ignora la altura
- Archivo: `lib/components/ground.dart:21`.
- Hoy siempre crea un `Segment` horizontal usando solo `size.x`, sin importar
  `size.y`. Los objetos altos del Tiled (61, 94, 96 px) se convierten en una
  simple «tapa»: el jugador atraviesa los costados.
- Mejora: distinguir plataforma delgada (`Segment` o caja fina) de bloque
  sólido (`Polygon.box` centrado en `pos + size / 2`), o crear cajas para
  todos los objetos.

### El filtro de colisiones desactiva todo el suelo al subir
- Archivo: `lib/main.dart:40-53` (`world.customFilterCallback`).
- Sirve para hacer plataformas *one-way*, pero al aplicarse a todos los
  `GroundBody` también permite atravesar bloques sólidos y paredes.
- Mejora: separar `PlatformBody` (se puede subir a través) de `SolidBody`
  (siempre sólido). Además hace que física y raycast coincidan mejor.

### `print` en producción
- Archivo: `lib/components/player.dart:91, 143, 330`.
- Se ejecutan al soltar teclas y en el log de depuración del raycast.
- Mejora: meterlos detrás de un flag en `DebugConfig` (p. ej.
  `DebugConfig.showLogs`) o eliminarlos.

### El movimiento depende de eventos, no de estado por frame
- Archivo: `lib/components/player.dart:84-195` (`onKeyEvent`).
- `_playerMove.x` se actualiza solo cuando llega un evento de teclado; al
  perder foco o combinar teclas puede quedar velocidad residual.
- Mejora: `onKeyEvent` solo para acciones puntuales (salto, doble salto, dash)
  y `update(dt)` calculando la velocidad horizontal a partir de las teclas
  presionadas en ese frame.

### Limpieza y detalles sueltos
- Hay ~100 líneas de código comentado en `player.dart` y `main.dart`.
- `shiftLeft` para correr, pero falta `shiftRight` (arreglo de una línea).
- Cámara sin límites (`lib/main.dart:35-36`): añadir `camera.bounds` con el
  tamaño del mapa para no mostrar fuera de él, y opcionalmente un pequeño
  *look-ahead* hacia la dirección de movimiento.

---

## 2. Sensación de juego (lo que más se nota al jugar)

- **Coyote time (~0.1 s)**: permitir saltar justo después de salir del borde de
  una plataforma.
- **Jump buffer (~0.1 s)**: si se presiona Space apenas antes de aterrizar,
  el salto se ejecuta al tocar el suelo.
- **Salto variable**: soltar Space durante el ascenso reduce la velocidad
  vertical, permitiendo saltos cortos y largos con la misma tecla.
- **Revisar el doble salto**: hoy `_timeToDoubleJump = 0.5`
  (`player.dart:152`) obliga a esperar medio segundo en el aire antes de
  poder usarlo; normalmente se habilita en cuanto se deja el suelo (o con un
  margen pequeño).
- **Dash con cooldown y estela**: `C` se puede repetir cada `_dashDuration =
  0.15` sin límite (`player.dart:180-188`); añadir tiempo de recarga, estela
  visual y quizá una leve cancelación de la caída.
- **Aterrizaje con feedback**: activar `enableHitEvents` en `ShapeDef` y usar
  `world.contactEvents.hit` para polvo, un pequeño *squash* del sprite o
  sonido cuando la caída fue fuerte.

---

## 3. Aprovechar el raycast implementado

El haz en tiempo real (`_updateJumpRaycast()` + `JumpRaycastEffect`) ya da
`origin`, `hitPoint`, `normal` y distancia al suelo en cada frame. Posibles
usos:

- **Sombra proyectada**: dibujar una sombra elíptica en `hitPoint`, más
  pequeña y tenue cuanto más alto esté el personaje. Mejora mucho la lectura
  de altura en un juego de plataformas.
- **Marcador de aterrizaje**: además del haz, una mira en `hitPoint` (o
  predecir el punto de caída usando la velocidad actual).
- **Refuerzo del sensor de suelo**: complementar `GroundSensorState` con el
  rayo para evitar fallos en bordes o contactos que parpadean.
- **Detección de huecos**: lanzar un rayo corto hacia adelante/diagonal para
  avisar o frenar antes de correr hacia un vacío.
- **Pulso / escáner**: el `pulse()` cada `0.2 s` ya sirve para modular la
  sombra, el anillo de impacto o iluminar plataformas cercanas.

---

## 4. Objetivo y contenido (hoy no hay meta)

- **Muerte y reinicio**: `deadAnimation` está cargada en
  `lib/components/player.dart:483` y declarada en `lib/components/character.dart:22`,
  pero **nunca se usa**. Falta estado `dead`, límite de caída o sensor de
  peligro, pantalla de «Game Over» y reinicio con `R`.
- **Meta de nivel y checkpoints**: el mapa es vertical; una bandera/portal
  arriba y puntos de control intermedios dan propósito al recorrido.
- **Coleccionables**: huevos, frutas o monedas con contador (sensor físico o
  comprobación por distancia).
- **Enemigos y peligros**: pinchos, bloques que caen o un enemigo que patrulla,
  reutilizando `ContactCallbacks`.
- **Power-ups**: doble salto extra, salto más alto o dash recargable.

---

## 5. Pulido

- **Audio**: saltos, doble salto, dash, aterrizaje y música. Requiere agregar
  `flame_audio` al `pubspec.yaml` y los assets de sonido.
- **HUD**: vidas, monedas, tiempo e indicador de disponibilidad del doble
  salto / dash.
- **Extender `DebugConfig`**: flags `showHitboxes`, `showLogs`,
  `showRaycast`, `showFps` para depurar sin editar código.
- **Controles**: botones táctiles o gamepad si se publica en web/móvil.

---

## Orden sugerido de implementación

1. Arreglar `GroundBody` y separar plataformas *one-way* de bloques sólidos
   (base de todo lo demás).
2. Coyote time + jump buffer + salto variable (mejora inmediata del control).
3. Sombra con el raycast + polvo al aterrizar (retroalimentación visual).
4. Muerte/reinicio usando `deadAnimation` + meta y checkpoints (nivel
   jugable de principio a fin).
5. Coleccionables, audio y HUD.
