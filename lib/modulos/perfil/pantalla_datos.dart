import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/sesion.dart';
import 'datos_perfil.dart';

/// Nombre, apellido y DUI. Al guardar devuelve el aviso para Mi perfil.
class PantallaDatos extends ConsumerStatefulWidget {
  const PantallaDatos(this.perfil, {super.key});

  final Perfil perfil;

  @override
  ConsumerState<PantallaDatos> createState() => _PantallaDatosState();
}

class _PantallaDatosState extends ConsumerState<PantallaDatos> {
  late final _nombres = TextEditingController(text: widget.perfil.nombres);
  late final _apellidos = TextEditingController(text: widget.perfil.apellidos);
  late final _usuario = TextEditingController(text: widget.perfil.usuario);
  late final _dui = TextEditingController(text: widget.perfil.dui);

  /// Ya se intentó guardar: se marcan los errores.
  bool _validado = false;
  bool _ocupado = false;
  String? _fallo;

  @override
  void dispose() {
    for (final c in [_nombres, _apellidos, _usuario, _dui]) {
      c.dispose();
    }
    super.dispose();
  }

  /// El servidor exige 4 caracteres; el DUI puede ir vacío.
  static String? _error(TextEditingController c, {bool opcional = false}) {
    final largo = c.text.trim().length;
    return largo >= 4 || (opcional && largo == 0) ? null : 'Mínimo 4 caracteres';
  }

  Future<void> _guardar() async {
    soltarTeclado();
    if (_error(_nombres) != null || _error(_apellidos) != null || _error(_dui, opcional: true) != null) {
      return setState(() => _validado = true);
    }
    setState(() {
      _ocupado = true;
      _fallo = null;
    });
    final nombres = _nombres.text.trim(), apellidos = _apellidos.text.trim();
    try {
      await ref.read(servicioPerfilProvider).guardar(nombres: nombres, apellidos: apellidos, dui: _dui.text.trim());
      await ref.read(sesionProvider.notifier).cambiarNombre(nombres, apellidos);
      ref.invalidate(perfilProvider);
      if (mounted) context.pop('Tus datos se actualizaron.');
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _fallo = e.mensaje;
      });
    }
  }

  Campo _campo(String etiqueta, TextEditingController control, {bool opcional = false}) => Campo(
    etiqueta,
    control: control,
    bloqueado: _ocupado,
    accion: opcional ? TextInputAction.done : TextInputAction.next,
    error: _validado ? _error(control, opcional: opcional) : null,
    alCambiar: _validado ? (_) => setState(() {}) : null,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_ocupado,
    child: Pantalla(
      separacion: 14,
      superior: BarraSuperior('Información personal', alVolver: () => _ocupado ? null : context.pop()),
      inferior: BarraAccion(
        children: [Boton(_ocupado ? 'Guardando…' : 'Actualizar', alto: 52, ocupado: _ocupado, alTocar: _guardar)],
      ),
      children: [
        if (_fallo != null) Aviso(TipoAviso.error, 'No se pudieron guardar tus datos', detalle: _fallo),
        _campo('Nombre', _nombres),
        _campo('Apellido', _apellidos),
        Campo('Usuario', control: _usuario, bloqueado: true, ayuda: 'No se puede cambiar.'),
        _campo('DUI', _dui, opcional: true),
      ],
    ),
  );
}
