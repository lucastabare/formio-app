import 'treadmill.dart';

/// Sesión de cinta en curso: cronómetro con pausa, velocidad e inclinación
/// que cambian por tramos y kcal en vivo con la ecuación ACSM. [now] se
/// inyecta para poder testearla.
class TreadmillRun {
  TreadmillRun({
    required double velocidadKmh,
    required double inclinacionPct,
    required this.pesoKg,
    DateTime Function()? now,
  })  : _velocidad = velocidadKmh,
        _inclinacion = inclinacionPct,
        _now = now ?? DateTime.now;

  final DateTime Function() _now;

  /// Peso para las kcal en vivo (el último pesaje). Null: no se estiman.
  final double? pesoKg;

  double _velocidad;
  double _inclinacion;
  DateTime? _inicio;
  DateTime? _inicioTramo;
  final List<TramoCinta> _tramos = [];

  double get velocidadKmh => _velocidad;
  double get inclinacionPct => _inclinacion;
  DateTime? get inicio => _inicio;
  bool get started => _inicio != null;
  bool get running => _inicioTramo != null;

  /// Tramos cerrados más el actual hasta ahora.
  List<TramoCinta> get tramos => [
        ..._tramos,
        if (_inicioTramo != null)
          TramoCinta(duracion: _now().difference(_inicioTramo!), velocidadKmh: _velocidad, inclinacionPct: _inclinacion),
      ];

  Duration get elapsed => tramos.fold(Duration.zero, (a, t) => a + t.duracion);

  double? get kcal {
    final peso = pesoKg;
    if (peso == null) return null;
    return tramos.fold<double>(
      0,
      (a, t) => a + acsmKcal(velocidadKmh: t.velocidadKmh, inclinacionPct: t.inclinacionPct, pesoKg: peso, minutos: t.minutos),
    );
  }

  void start() {
    if (running) return;
    final now = _now();
    _inicio ??= now;
    _inicioTramo = now;
  }

  void pause() {
    if (!running) return;
    _closeTramo();
    _inicioTramo = null;
  }

  void setVelocidad(double v) => _change(() => _velocidad = _clamp(v, TreadmillLimits.minVelocidad, TreadmillLimits.maxVelocidad, 10));

  void setInclinacion(double g) =>
      _change(() => _inclinacion = _clamp(g, TreadmillLimits.minInclinacion, TreadmillLimits.maxInclinacion, 10));

  /// Un cambio con la cinta andando cierra el tramo y abre otro.
  void _change(void Function() apply) {
    if (running) {
      _closeTramo();
      apply();
      _inicioTramo = _now();
    } else {
      apply();
    }
  }

  void _closeTramo() {
    final desde = _inicioTramo!;
    final d = _now().difference(desde);
    if (d > Duration.zero) {
      _tramos.add(TramoCinta(duracion: d, velocidadKmh: _velocidad, inclinacionPct: _inclinacion));
    }
  }

  static double _clamp(double v, double min, double max, int f) => ((v.clamp(min, max)) * f).roundToDouble() / f;

  /// Minutos enteros que se guardan (la API pide 1–180).
  int get minutosAGuardar {
    final m = (elapsed.inSeconds / 60).round();
    return m.clamp(0, TreadmillLimits.maxMinutos);
  }

  /// Lo que se manda al terminar, o null si no llegó a un minuto.
  NuevaSesionCinta? toNuevaSesion({String? nota}) {
    final minutos = minutosAGuardar;
    if (_inicio == null || minutos < 1) return null;
    final mix = mezclarTramos(tramos);
    return NuevaSesionCinta(
      fechaHoraInicio: _inicio!,
      minutos: minutos,
      velocidadKmh: mix.velocidadKmh.clamp(TreadmillLimits.minVelocidad, TreadmillLimits.maxVelocidad),
      inclinacionPct: mix.inclinacionPct.clamp(TreadmillLimits.minInclinacion, TreadmillLimits.maxInclinacion),
      nota: nota,
    );
  }
}
