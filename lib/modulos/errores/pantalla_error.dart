import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import 'datos_errores.dart';

enum _EnCurso { reenviando, anulando }

/// Una factura rechazada: qué falló, corregir el cliente, reenviar o anular.
class PantallaError extends ConsumerStatefulWidget {
  const PantallaError(this.id, {super.key});

  final int id;

  @override
  ConsumerState<PantallaError> createState() => _PantallaErrorState();
}

class _PantallaErrorState extends ConsumerState<PantallaError> {
  _EnCurso? _enCurso;

  /// Título y detalle del último fallo.
  (String, String)? _fallo;

  Future<void> _reenviar(FacturaConError f) async {
    final seguir = await confirmar(
      context,
      nombre: '¿Está seguro?',
      mensaje: Text('Verifica que la información esté correcta antes de reenviar.', style: texto(16)),
      aceptar: 'Sí, reenviar',
    );
    if (!seguir || !mounted) return;
    await _hacer(_EnCurso.reenviando, () async {
      final observaciones = await ref.read(servicioErroresProvider).reenviar(f.id);
      if (observaciones.isEmpty) {
        _terminar('DTE procesado correctamente', '${_conArticulo(f)} ${sinCeros(f.numero)} ya está en Emitidas.');
      } else {
        _fallo = ('Hacienda volvió a rechazar el documento', 'Revisa las observaciones antes de reenviar.');
      }
    });
  }

  Future<void> _anular(FacturaConError f) async {
    final seguir = await confirmar(
      context,
      nombre: '¿Está seguro?',
      mensaje: Text.rich(
        TextSpan(
          text: 'Estás por anular ${_conArticulo(f).toLowerCase()} ',
          children: [
            TextSpan(
              text: f.numero,
              style: const TextStyle(fontWeight: negrita),
            ),
            const TextSpan(text: '. El número ya usado no se recupera.'),
          ],
        ),
        style: texto(16),
      ),
      aceptar: 'Sí, anular',
      icono: 'delete-bin-line',
      peligro: true,
    );
    if (!seguir || !mounted) return;
    await _hacer(_EnCurso.anulando, () async {
      await ref.read(servicioErroresProvider).anular(f.id);
      _terminar('Factura anulada correctamente');
    });
  }

  Future<void> _hacer(_EnCurso accion, Future<void> Function() trabajo) async {
    setState(() {
      _enCurso = accion;
      _fallo = null;
    });
    try {
      await trabajo();
    } on ErrorApi catch (e) {
      _fallo = e.esDeConexion && e.dudoso
          ? ('No recibimos respuesta', 'Si la factura ya no aparece aquí, la operación sí se completó.')
          : ('No se pudo completar', e.mensaje);
    }
    if (!mounted) return;
    setState(() => _enCurso = null);
    // Trae las observaciones nuevas, o comprueba qué pasó tras un corte.
    if (_fallo != null) ref.invalidate(erroresProvider);
  }

  void _terminar(String titulo, [String? detalle]) {
    ref.read(resultadoErroresProvider.notifier).mostrar(titulo, detalle);
    ref.read(cambiosProvider.notifier).avisar();
    if (mounted) context.pop();
  }

  static String _conArticulo(FacturaConError f) {
    final tipo = f.tipo.toLowerCase();
    return '${tipo.startsWith('factura') || tipo.startsWith('nota') ? 'La' : 'El'} $tipo';
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(erroresProvider);
    final f = estado.value?.facturas.where((f) => f.id == widget.id).firstOrNull;
    final ocupada = _enCurso != null;
    return PopScope(
      canPop: !ocupada,
      child: Pantalla(
        superior: BarraSuperior(
          f?.tipo ?? 'Factura',
          detalle: f == null ? null : 'N.º ${f.numero}',
          alVolver: ocupada ? null : context.pop,
        ),
        inferior: f == null || f.procesando
            ? null
            : BarraAccion(
                children: [
                  Boton(
                    _enCurso == _EnCurso.reenviando ? 'Enviando…' : 'Reenviar',
                    icono: 'mail-send-line',
                    alto: 52,
                    ocupado: _enCurso == _EnCurso.reenviando,
                    alTocar: ocupada ? null : () => _reenviar(f),
                  ),
                ],
              ),
        alFondo: f == null || f.anexada
            ? null
            : Tarjeta(
                relleno: const EdgeInsets.all(4),
                child: SizedBox(
                  width: double.infinity,
                  child: Boton(
                    _enCurso == _EnCurso.anulando ? 'Anulando…' : 'Anular',
                    tipo: TipoBoton.textoPeligro,
                    icono: 'delete-bin-line',
                    ocupado: _enCurso == _EnCurso.anulando,
                    alTocar: ocupada ? null : () => _anular(f),
                  ),
                ),
              ),
        children: [
          if (f != null)
            ..._contenido(f, ocupada: ocupada)
          else if (estado.hasError && !estado.isLoading)
            Vacio.error(
              'Error al cargar la factura',
              detalle: mensajeDe(estado.error!),
              alReintentar: () => ref.invalidate(erroresProvider),
            )
          else if (estado.isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(child: Girador(tamano: 32, color: Colores.enlace)),
            )
          else
            const Vacio(
              icono: 'checkbox-circle-fill',
              mensaje: 'Esta factura ya no tiene errores',
              detalle: 'Búscala en Emitidas.',
            ),
        ],
      ),
    );
  }

  List<Widget> _contenido(FacturaConError f, {required bool ocupada}) => [
    if (_fallo case (final titulo, final detalle)) Aviso(TipoAviso.error, titulo, detalle: detalle),
    Tarjeta.columna(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (f.procesando) const Etiqueta.procesando() else const Etiqueta.errorDte(),
            if (f.anexada && !f.procesando) const Etiqueta.enContingencia(),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(dinero(f.total), style: importe(34)),
            ),
            Text([if (f.fecha != null) fecha(f.fecha!), f.cliente].join(' · '), style: apagado(14)),
          ],
        ),
      ],
    ),
    Tarjeta.columna(
      children: [
        Semantics(
          header: true,
          child: Text(f.fueConexion ? 'No se pudo enviar' : 'Observaciones de Hacienda', style: titulo(16)),
        ),
        SelectableText(
          f.observaciones,
          style: texto(15, color: Colores.error, peso: media),
        ),
        Text(
          f.fueConexion
              ? 'Los datos de la factura no tienen observaciones. Puedes reenviarla.'
              : 'Antes de reenviar, resuelve los detalles mencionados o anula y crea nuevamente la factura.',
          style: apagado(14),
        ),
      ],
    ),
    if (!f.fueConexion) ...[
      if (f.tieneCliente)
        Tarjeta(
          relleno: EdgeInsets.zero,
          child: FilaEnlace(
            'Corregir datos del cliente',
            icono: 'user-line',
            alto: 56,
            alTocar: () {
              if (!ocupada) context.push('/cliente/${f.idCliente}/editar');
            },
          ),
        ),
      Text(
        'Los datos de la empresa se corrigen en el panel web. Los productos y montos no cambian al reenviar.',
        style: apagado(14),
      ),
    ],
    if (f.anexada)
      Text(
        f.procesando ? 'Ya anexada a una contingencia' : 'Ya anexada a una contingencia. Solo se puede reenviar.',
        style: apagado(14),
      ),
  ];
}
