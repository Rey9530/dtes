import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import 'marco_acceso.dart';

class PantallaLogin extends ConsumerStatefulWidget {
  const PantallaLogin({super.key});

  @override
  ConsumerState<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends ConsumerState<PantallaLogin> {
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  String? _errorCorreo;
  String? _errorClave;
  String? _error;
  bool _ocupado = false;

  @override
  void dispose() {
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  /// Vuelve con el correo que se usó al recuperar la contraseña.
  Future<void> _recuperar() async {
    final correo = await context.push<String>('/login/recuperar', extra: _correo.text.trim());
    if (!mounted) return;
    setState(() {
      if (correo != null) _correo.text = correo;
      _clave.clear();
      _error = _errorCorreo = _errorClave = null;
    });
  }

  Future<void> _entrar() async {
    final correo = _correo.text.trim();
    setState(() {
      _error = null;
      _errorCorreo = correo.isEmpty
          ? 'El correo es requerido'
          : esCorreo(correo)
          ? null
          : 'El correo debe ser válido';
      _errorClave = _clave.text.isEmpty ? 'La contraseña es requerida' : null;
    });
    if (_ocupado || _errorCorreo != null || _errorClave != null) return;

    soltarTeclado();
    setState(() => _ocupado = true);
    try {
      await ref.read(sesionProvider.notifier).entrar(correo, _clave.text);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        // El servidor responde 404 tanto si falla el correo como la contraseña.
        _error = e is ErrorApi && e.codigo == 404 ? 'El usuario o clave son incorrectos' : mensajeDe(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final vencida = ref.watch(sesionProvider.select((s) => s.vencida));
    return MarcoAcceso(
      altoLogo: 120,
      altoCabecera: 240,
      pie: const Soporte('¿Necesitas ayuda? Contacta a soporte', derechos: true),
      children: [
        const TituloAcceso('Iniciar sesión', 'Ingresa tus credenciales para continuar.'),
        if (_error != null)
          Aviso(TipoAviso.error, _error!)
        else if (vencida)
          const Aviso(TipoAviso.alerta, 'Tu sesión venció. Inicia sesión de nuevo.'),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              Campo(
                'Correo electrónico',
                identificador: 'login_correo',
                control: _correo,
                pista: 'nombre@empresa.com',
                icono: 'mail-line',
                teclado: TextInputType.emailAddress,
                accion: TextInputAction.next,
                autocompletar: const [AutofillHints.username],
                error: _errorCorreo,
              ),
              Campo(
                'Contraseña',
                identificador: 'login_clave',
                control: _clave,
                pista: 'Tu contraseña',
                icono: 'lock-line',
                clave: true,
                accion: TextInputAction.done,
                autocompletar: const [AutofillHints.password],
                error: _errorClave,
                alEnviar: (_) => _entrar(),
              ),
            ],
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -16),
          child: Align(
            alignment: Alignment.centerRight,
            child: Boton(
              '¿Olvidaste tu contraseña?',
              tipo: TipoBoton.texto,
              tamanoTexto: 15,
              margen: 4,
              alTocar: _recuperar,
            ),
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -16),
          child: Boton(
            _ocupado ? 'Verificando…' : 'Iniciar sesión',
            identificador: 'login_entrar',
            ocupado: _ocupado,
            alTocar: _entrar,
          ),
        ),
      ],
    );
  }
}
