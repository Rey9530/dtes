import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/sesion.dart';
import 'marco_acceso.dart';

/// Sustituye a toda la app cuando el servidor responde 402. Sin montos ni pagos.
class PantallaBloqueada extends ConsumerStatefulWidget {
  const PantallaBloqueada({super.key});

  @override
  ConsumerState<PantallaBloqueada> createState() => _PantallaBloqueadaState();
}

class _PantallaBloqueadaState extends ConsumerState<PantallaBloqueada> {
  bool _ocupado = false;
  bool _fallo = false;

  Future<void> _reintentar() async {
    setState(() {
      _ocupado = true;
      _fallo = false;
    });
    var fallo = false;
    try {
      await ref.read(sesionProvider.notifier).consultarCuenta();
    } on ErrorApi {
      fallo = true;
    }
    if (mounted) {
      setState(() {
        _ocupado = false;
        _fallo = fallo;
      });
    }
  }

  @override
  Widget build(BuildContext context) => MarcoAcceso(
    children: [
      const ResultadoAcceso(
        icono: 'lock-line',
        nombre: 'Cuenta bloqueada',
        detalle: 'Revisa el panel web para más información.',
      ),
      if (_fallo) const Aviso(TipoAviso.error, 'No pudimos consultar tu cuenta', detalle: 'Revisa tu conexión.'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Boton(
            _ocupado ? 'Consultando tu cuenta…' : 'Reintentar',
            icono: 'refresh-line',
            ocupado: _ocupado,
            alTocar: _reintentar,
          ),
          Boton('Cerrar sesión', tipo: TipoBoton.texto, alTocar: ref.read(sesionProvider.notifier).salir),
        ],
      ),
    ],
  );
}
