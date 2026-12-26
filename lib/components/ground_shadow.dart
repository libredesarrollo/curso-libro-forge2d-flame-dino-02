import 'dart:ui';

import 'package:flame/components.dart';

/// Sombra elíptica dibujada en el punto donde el raycast toca el suelo.
///
/// Vive en el `world` (coordenadas en metros, igual que [JumpRaycastEffect]) y
/// se actualiza con la distancia entre el jugador y el impacto del rayo: cuanto
/// más alto está el personaje, más pequeña y más tenue se vuelve la sombra.
/// [priority] negativo la coloca detrás del sprite para no taparle los pies.
class GroundShadowEffect extends PositionComponent {
  GroundShadowEffect({
    this.baseWidth = 4.6,
    this.baseHeight = 1.2,
    this.maxHeight = 18.0,
    this.maxOpacity = 0.38,
    this.minOpacity = 0.06,
  }) : super(
          position: Vector2.zero(),
          anchor: Anchor.center,
          priority: -10,
        );

  /// Tamaño de la sombra cuando el jugador está apoyado (en metros).
  final double baseWidth;
  final double baseHeight;

  /// Altura a partir de la cual la sombra alcanza su tamaño y opacidad mínimos.
  final double maxHeight;

  /// Opacidad en el suelo y en lo más alto, respectivamente.
  final double maxOpacity;
  final double minOpacity;

  /// Qué tan rápido se suavizan cambios de posición, tamaño y opacidad.
  static const double _smoothing = 18.0;

  /// Duración del leve destello ligado al pulso del raycast (0.2 s).
  static const double _pulseDuration = 0.2;

  final Vector2 _targetPosition = Vector2.zero();
  double _targetScale = 1.0;
  double _targetOpacity = 1.0;
  double _currentScale = 1.0;
  double _currentOpacity = 1.0;
  double _pulseGlow = 0;
  bool _hasGround = true;
  bool _initialized = false;

  /// Actualiza la sombra con el resultado del raycast: se sitúa en [hitPoint]
  /// y se encoge/atenúa según [heightAboveGround] (metros sobre el suelo).
  void setFromRaycast(Vector2 hitPoint, double heightAboveGround) {
    _hasGround = true;
    _targetPosition.setValues(hitPoint.x, hitPoint.y);
    final t = heightAboveGround.clamp(0.0, maxHeight) / maxHeight;
    _targetScale = 1.0 - t * 0.65; // de 1.0 en el suelo a 0.35 arriba
    _targetOpacity = maxOpacity - t * (maxOpacity - minOpacity);
  }

  /// Sombra compacta y oscura mientras el jugador está apoyado en [groundY].
  void setGrounded(double x, double groundY) {
    _hasGround = true;
    _targetPosition.setValues(x, groundY);
    _targetScale = 1.0;
    _targetOpacity = maxOpacity;
  }

  /// El rayo no encontró suelo a la distancia máxima: apaga la sombra suave.
  void hide() => _hasGround = false;

  /// Pequeño destello sincronizado con el pulso del raycast cada 0.2 s.
  void pulse() => _pulseGlow = 1.0;

  @override
  void update(double dt) {
    super.update(dt);

    // En el primer frame situamos la sombra directamente en su sitio para que
    // no "vuele" desde el origen del mundo hasta los pies del jugador.
    if (!_initialized) {
      position.setFrom(_targetPosition);
      _currentScale = _targetScale;
      _currentOpacity = _targetOpacity;
      _initialized = true;
    }

    if (!_hasGround) _targetOpacity = 0;

    final k = (dt * _smoothing).clamp(0.0, 1.0);
    position.lerp(_targetPosition, k);
    _currentScale += (_targetScale - _currentScale) * k;
    _currentOpacity += (_targetOpacity - _currentOpacity) * k;
    _pulseGlow = (_pulseGlow - dt / _pulseDuration).clamp(0.0, 1.0);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final alpha = (_currentOpacity + _pulseGlow * 0.08).clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: baseWidth * _currentScale,
        height: baseHeight * _currentScale,
      ),
      Paint()..color = const Color(0xFF000000).withValues(alpha: alpha),
    );
  }
}
