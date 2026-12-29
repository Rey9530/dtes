import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import 'datos_errores.dart';
import 'lista_errores.dart';

enum _Paso { facturas, periodo, motivo, revision, fallida }

/// Contingencia: elegir facturas, período, motivo y revisión.
class PantallaContingencia extends ConsumerStatefulWidget {
  const PantallaContingencia({super.key});

  @override
  ConsumerState<PantallaContingencia> createState() => _PantallaContingenciaState();
}

class _PantallaContingenciaState extends ConsumerState<PantallaContingencia> {
  _Paso _paso = _Paso.facturas;
  final _elegidas = <int, FacturaConError>{};
  final _motivo = TextEditingController();

  // Se propone el día de hoy; las horas las pone el usuario porque se declaran a Hacienda.
  DateTime? _fechaInicio = hoy();
  DateTime? _fechaFin = hoy();
  TimeOfDay? _horaInicio;
  TimeOfDay? _horaFin;
  (int, String)? _tipo;

  /// Ya se intentó continuar en este paso: se marcan los campos que faltan.
  bool _validado = false;
  bool _enviando = false;

  /// Hacienda contestó, así que las facturas seguro quedaron en esta contingencia.
  bool _anexadas = false;

  /// Título y detalle del último fallo.
  (String, String?)? _fallo;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  DateTime? get _inicio => _unir(_fechaInicio, _horaInicio);
  DateTime? get _fin => _unir(_fechaFin, _horaFin);

  static DateTime? _unir(DateTime? f, TimeOfDay? h) =>
      f == null || h == null ? null : DateTime(f.year, f.month, f.day, h.hour, h.minute);

  void _ir(_Paso paso) => setState(() {
    _paso = paso;
    _validado = false;
    _fallo = null;
  });

  void _volver() {
    if (_enviando) return;
    if (_paso == _Paso.facturas || _paso == _Paso.fallida) return context.pop();
    _ir(_Paso.values[_paso.index - 1]);
  }

  void _continuar() {
    FocusScope.of(context).unfocus();
    final completo = switch (_paso) {
      _Paso.periodo => _inicio != null && _fin != null,
      _Paso.motivo => _tipo != null && _motivo.text.trim().isNotEmpty,
      _ => true,
    };
    if (!completo) return setState(() => _validado = true);
    if (_paso == _Paso.periodo && _inicio!.isAfter(_fin!)) {
      return setState(() => _fallo = ('La fecha de inicio no puede ser mayor a la fecha de fin', null));
    }
    _ir(_Paso.values[_paso.index + 1]);
  }

  Future<void> _enviar() async {
    setState(() {
      _enviando = true;
      _fallo = null;
    });
    var paso = _Paso.fallida;
    try {
      final observaciones = await ref
          .read(servicioErroresProvider)
          .crearContingencia(
            Contingencia(inicio: _inicio!, fin: _fin!, tipo: _tipo!.$1, motivo: _motivo.text.trim()),
            _elegidas.keys.toList(),
          );
      if (observaciones.isEmpty) {
        ref
            .read(resultadoErroresProvider.notifier)
            .mostrar(
              'Contingencia enviada',
              'Hacienda recibió el evento. Las facturas se envían después en lote; revisa aquí su estado.',
            );
        ref.read(cambiosProvider.notifier).avisar();
        if (mounted) context.pop();
        return;
      }
      _anexadas = true;
      _fallo = ('Hacienda rechazó la contingencia', observaciones);
    } on ErrorApi catch (e) {
      // Si no salió del teléfono o el servidor no la aceptó, no se anexó nada y se puede repetir.
      if (!e.dudoso) paso = _Paso.revision;
      _fallo = (e.esDeConexion && e.dudoso ? 'No recibimos respuesta' : 'No se pudo crear la contingencia', e.mensaje);
    }
    if (!mounted) return;
    ref.read(cambiosProvider.notifier).avisar();
    setState(() {
      _enviando = false;
      _paso = paso;
    });
  }

  Future<void> _elegirFecha(DateTime? actual, ValueChanged<DateTime> usar) async {
    FocusScope.of(context).unfocus();
    final f = await elegirFecha(context, actual ?? hoy());
    if (f != null && mounted) setState(() => usar(f));
  }

  Future<void> _elegirHora(TimeOfDay? actual, ValueChanged<TimeOfDay> usar) async {
    FocusScope.of(context).unfocus();
    final h = await elegirHora(context, actual ?? TimeOfDay.fromDateTime(ahora()));
    if (h != null && mounted) setState(() => usar(h));
  }

  @override
  Widget build(BuildContext context) {
    final cuantas = _elegidas.length;
    return PopScope(
      canPop: _paso == _Paso.facturas || _paso == _Paso.fallida,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _volver();
      },
      child: _paso == _Paso.facturas
          ? _seleccion(cuantas)
          : Pantalla(
              separacion: 14,
              superior: Column(
                children: [
                  BarraSuperior(
                    'Generar contingencia',
                    detalle: cuantos(cuantas, 'factura', 'facturas'),
                    alVolver: _enviando ? null : _volver,
                    cerrar: _paso == _Paso.fallida,
                  ),
                  if (_paso != _Paso.fallida)
                    Pasos(nombres: const ['Período', 'Motivo', 'Revisión'], actual: _paso.index - 1),
                ],
              ),
              inferior: BarraAccion(
                children: [
                  switch (_paso) {
                    _Paso.revision => Boton(
                      _enviando ? 'Enviando…' : 'Crear contingencia',
                      alto: 52,
                      ocupado: _enviando,
                      alTocar: _enviar,
                    ),
                    _Paso.fallida => Boton('Ver facturas con errores', alto: 52, alTocar: context.pop),
                    _ => Boton('Continuar', alto: 52, alTocar: _continuar),
                  },
                ],
              ),
              children: switch (_paso) {
                _Paso.periodo => _periodo(),
                _Paso.motivo => _camposMotivo(),
                _Paso.revision => _revision(),
                _ => _fallida(),
              },
            ),
    );
  }

  Widget _seleccion(int cuantas) {
    final facturas = ref.watch(erroresProvider).value?.facturas ?? const [];
    final hayOtras = facturas.any((f) => !f.anexada && !f.admiteContingencia);
    return Pantalla(
      superior: BarraSuperior(
        'Seleccionar facturas',
        detalle: cuantas == 0 ? null : cuantos(cuantas, 'seleccionada', 'seleccionadas'),
        alVolver: _volver,
        cerrar: true,
        rotuloVolver: 'Cancelar selección',
      ),
      contenido: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverTarjeta(
                  filas: facturas.length,
                  constructor: (i) {
                    final f = facturas[i];
                    return FilaConError(
                      f,
                      seleccion: true,
                      elegida: _elegidas.containsKey(f.id),
                      alTocar: f.admiteContingencia
                          ? () => setState(() => _elegidas.remove(f.id) == null ? _elegidas[f.id] = f : null)
                          : null,
                    );
                  },
                ),
                SliverPadding(
                  padding: const EdgeInsets.only(top: 16),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'Las facturas que ya están en una contingencia no se pueden volver a incluir.'
                      '${hayOtras ? ' Solo se admiten facturas y créditos fiscales.' : ''}',
                      style: apagado(14),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      inferior: BarraAccion(
        children: [
          Boton('Crear contingencia', alto: 52, alTocar: cuantas == 0 ? null : () => _ir(_Paso.periodo)),
          if (cuantas == 0) const MotivoBloqueo('Selecciona una o más facturas'),
        ],
      ),
    );
  }

  List<Widget> _periodo() {
    String? falta(Object? valor) => _validado && valor == null ? 'Campo requerido' : null;
    Widget dia(String etiqueta, DateTime? valor, ValueChanged<DateTime> usar) => Expanded(
      child: CampoLista(
        etiqueta,
        valor: valor == null ? null : fecha(valor),
        pista: 'dd/mm/aaaa',
        icono: 'calendar-line',
        flecha: null,
        error: falta(valor),
        alTocar: () => _elegirFecha(valor, usar),
      ),
    );
    Widget momento(String etiqueta, TimeOfDay? valor, ValueChanged<TimeOfDay> usar) => Expanded(
      child: CampoLista(
        etiqueta,
        valor: valor == null ? null : hora(DateTime(2000, 1, 1, valor.hour, valor.minute)),
        pista: '00:00',
        icono: 'time-line',
        flecha: null,
        error: falta(valor),
        alTocar: () => _elegirHora(valor, usar),
      ),
    );
    return [
      Text('Indica desde cuándo y hasta cuándo no se pudo enviar a Hacienda.', style: apagado(15)),
      if (_fallo != null) Aviso(TipoAviso.error, _fallo!.$1),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          dia('Fecha inicio', _fechaInicio, (f) => _fechaInicio = f),
          momento('Hora inicio', _horaInicio, (h) => _horaInicio = h),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          dia('Fecha fin', _fechaFin, (f) => _fechaFin = f),
          momento('Hora fin', _horaFin, (h) => _horaFin = h),
        ],
      ),
    ];
  }

  List<Widget> _camposMotivo() => [
    CampoLista(
      'Tipo',
      valor: _tipo?.$2,
      pista: 'Seleccione',
      error: _validado && _tipo == null ? 'Seleccione el tipo de contingencia.' : null,
      alTocar: () async {
        FocusScope.of(context).unfocus();
        final motivos = ref.read(erroresProvider).value?.motivos ?? const [];
        final id = await elegirOpcion(context, nombre: 'Tipo', opciones: motivos, actual: _tipo?.$1);
        if (id != null && mounted) setState(() => _tipo = motivos.firstWhere((m) => m.$1 == id));
      },
    ),
    Campo(
      'Motivo',
      control: _motivo,
      pista: 'Ingrese el motivo…',
      variasLineas: true,
      maximo: 500,
      ayuda: 'Máximo 500 caracteres',
      error: _validado && _motivo.text.trim().isEmpty ? 'Ingrese el motivo.' : null,
      alCambiar: (_) => setState(() {}),
    ),
  ];

  List<Widget> _revision() => [
    if (_fallo case (final titulo, final detalle)) Aviso(TipoAviso.error, titulo, detalle: detalle),
    Text('Está por generar una contingencia compuesta por estas facturas.', style: apagado(15)),
    _incluidas(),
    Tarjeta.columna(
      children: [
        Text('Período', style: titulo(16)),
        ParValor('Inicio', fechaHora(_inicio!)),
        ParValor('Fin', fechaHora(_fin!)),
      ],
    ),
    Tarjeta.columna(
      children: [
        Text('Motivo', style: titulo(16)),
        Text(_tipo!.$2, style: texto(15)),
        Text(_motivo.text.trim(), style: apagado(14)),
      ],
    ),
  ];

  List<Widget> _fallida() => [
    Aviso(TipoAviso.error, _fallo!.$1, detalle: _fallo!.$2),
    _incluidas(),
    // Las facturas se anexan antes de avisar a Hacienda.
    _anexadas
        ? const Aviso(
            TipoAviso.alerta,
            'Estas facturas ya quedaron anexadas',
            detalle: 'Ahora solo se pueden reenviar una por una.',
          )
        : const Aviso(
            TipoAviso.alerta,
            'Estas facturas pudieron quedar anexadas',
            detalle: 'Revisa su estado en la lista antes de crear otra contingencia.',
          ),
  ];

  Widget _incluidas() => Tarjeta.columna(
    children: [
      Text('Facturas incluidas', style: titulo(16)),
      for (final f in _elegidas.values)
        MergeSemantics(
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(f.cliente, style: texto(15, peso: media)),
                    Text(f.nombre, style: apagado(14)),
                  ],
                ),
              ),
              Text(dinero(f.total), style: importe(15)),
            ],
          ),
        ),
    ],
  );
}
