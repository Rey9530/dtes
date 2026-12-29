import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import 'datos_perfil.dart';

/// Cambio de contraseña con la sesión abierta. Al guardar devuelve el aviso para Mi perfil.
class PantallaClave extends ConsumerStatefulWidget {
  const PantallaClave({super.key});

  @override
  ConsumerState<PantallaClave> createState() => _PantallaClaveState();
}

class _PantallaClaveState extends ConsumerState<PantallaClave> {
  static const _incorrecta = 'La clave actual es incorrecta';

  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _repetida = TextEditingController();
  String? _errorActual;
  String? _errorNueva;
  String? _errorRepetida;
  bool _ocupado = false;

  /// Título y detalle del último fallo.
  (String, String?)? _fallo;

  @override
  void dispose() {
    for (final c in [_actual, _nueva, _repetida]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    soltarTeclado();
    setState(() {
      _fallo = null;
      _errorActual = switch (_actual.text.length) {
        0 => 'Ingresa tu contraseña actual',
        // El servidor no acepta menos de 4; ninguna contraseña válida es tan corta.
        < 4 => _incorrecta,
        _ => null,
      };
      _errorNueva = _nueva.text.length < 8 ? 'Mínimo 8 caracteres' : null;
      _errorRepetida = _nueva.text == _repetida.text ? null : 'Las contraseñas no coinciden.';
    });
    if (_errorActual != null || _errorNueva != null || _errorRepetida != null) return;
    setState(() => _ocupado = true);
    try {
      await ref.read(servicioPerfilProvider).cambiarClave(actual: _actual.text, nueva: _nueva.text);
      if (mounted) context.pop('Tu contraseña se actualizó.');
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        if (e.mensaje == _incorrecta) {
          _errorActual = _incorrecta;
        } else if (e.esDeConexion && e.dudoso) {
          _fallo = ('No recibimos respuesta', 'Tu contraseña pudo cambiar. Si la actual ya no sirve, usa la nueva.');
        } else {
          _fallo = ('No se pudo actualizar la contraseña', e.mensaje);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_ocupado,
    child: Pantalla(
      separacion: 14,
      superior: BarraSuperior('Actualizar contraseña', alVolver: () => _ocupado ? null : context.pop()),
      inferior: BarraAccion(
        children: [
          Boton(_ocupado ? 'Guardando…' : 'Actualizar contraseña', alto: 52, ocupado: _ocupado, alTocar: _guardar),
        ],
      ),
      children: [
        if (_fallo case (final titulo, final detalle)) Aviso(TipoAviso.error, titulo, detalle: detalle),
        Campo(
          'Contraseña actual *',
          control: _actual,
          icono: 'lock-line',
          clave: true,
          bloqueado: _ocupado,
          autocompletar: const [AutofillHints.password],
          accion: TextInputAction.next,
          error: _errorActual,
        ),
        Campo(
          'Nueva contraseña *',
          control: _nueva,
          icono: 'lock-line',
          clave: true,
          bloqueado: _ocupado,
          ayuda: 'Mínimo 8 caracteres',
          autocompletar: const [AutofillHints.newPassword],
          accion: TextInputAction.next,
          error: _errorNueva,
        ),
        Campo(
          'Confirmar contraseña *',
          control: _repetida,
          icono: 'lock-line',
          clave: true,
          bloqueado: _ocupado,
          autocompletar: const [AutofillHints.newPassword],
          error: _errorRepetida,
          alEnviar: (_) => _guardar(),
        ),
      ],
    ),
  );
}
