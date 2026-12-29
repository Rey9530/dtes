import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/api.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'marco_acceso.dart';

enum _Paso { correo, codigo, clave, listo }

/// Recuperar la contraseña con un código enviado al correo.
class PantallaRecuperar extends ConsumerStatefulWidget {
  const PantallaRecuperar({super.key, this.correo});

  final String? correo;

  @override
  ConsumerState<PantallaRecuperar> createState() => _PantallaRecuperarState();
}

class _PantallaRecuperarState extends ConsumerState<PantallaRecuperar> {
  /// Reglas del servidor: un código por minuto y tres por hora.
  static const _espera = 60;
  static const _maximoEnvios = 3;

  late final _correo = TextEditingController(text: widget.correo);
  final _codigo = TextEditingController();
  final _clave = TextEditingController();
  final _repetida = TextEditingController();

  _Paso _paso = _Paso.correo;
  String _permiso = '';
  String? _error;
  String? _errorCorreo;
  String? _errorClave;
  String? _errorRepetida;
  bool _ocupado = false;

  /// Envíos por correo durante esta visita.
  final Map<String, List<DateTime>> _envios = {};
  Timer? _reloj;

  String get _correoEscrito => _correo.text.trim();

  @override
  void dispose() {
    _reloj?.cancel();
    for (final c in [_correo, _codigo, _clave, _repetida]) {
      c.dispose();
    }
    super.dispose();
  }

  List<DateTime> get _enviosRecientes => [
    for (final e in _envios[_correoEscrito] ?? <DateTime>[])
      if (DateTime.now().difference(e).inMinutes < 60) e,
  ];

  int get _segundosParaReenviar {
    final envios = _enviosRecientes;
    if (envios.isEmpty) return 0;
    return (_espera - DateTime.now().difference(envios.last).inSeconds).clamp(0, _espera);
  }

  /// Ejecuta una petición; mientras dura, los botones quedan desactivados.
  Future<bool> _intentar(Future<void> Function() accion, {void Function(ErrorApi)? alFallar}) async {
    if (_ocupado) return false;
    FocusScope.of(context).unfocus();
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await accion();
      return true;
    } on ErrorApi catch (e) {
      if (mounted) setState(() => alFallar == null ? _error = e.mensaje : alFallar(e));
      return false;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _enviarCodigo() async {
    setState(
      () => _errorCorreo = _correoEscrito.isEmpty
          ? 'El correo es requerido'
          : esCorreo(_correoEscrito)
          ? null
          : 'El correo debe ser válido',
    );
    if (_errorCorreo != null) return;
    // Volver con el mismo correo antes de un minuto no gasta otro envío: el código anterior sigue valiendo.
    if (_paso == _Paso.correo && _segundosParaReenviar > 0) {
      setState(() => _paso = _Paso.codigo);
      return;
    }
    final correo = _correoEscrito;
    final enviado = await _intentar(() => ref.read(apiProvider).post('/auth/recuperar-clave', {'usuario': correo}));
    if (!enviado || !mounted) return;
    setState(() {
      _envios.putIfAbsent(correo, () => []).add(DateTime.now());
      _codigo.clear();
      _paso = _Paso.codigo;
    });
    _reloj?.cancel();
    _reloj = Timer.periodic(const Duration(seconds: 1), (reloj) {
      setState(() {});
      if (_segundosParaReenviar == 0) reloj.cancel();
    });
  }

  Future<void> _verificar() async {
    if (_codigo.text.length < 6) return;
    final correcto = await _intentar(() async {
      final datos = await ref.read(apiProvider).post('/auth/verificar-codigo', {
        'usuario': _correoEscrito,
        'codigo': _codigo.text,
      });
      _permiso = datos['permiso'] as String;
    });
    if (correcto && mounted) setState(() => _paso = _Paso.clave);
  }

  Future<void> _guardar() async {
    setState(() {
      _errorClave = switch (_clave.text.length) {
        < 8 => 'Mínimo 8 caracteres',
        > 72 => 'Máximo 72 caracteres',
        _ => null,
      };
      _errorRepetida = _clave.text == _repetida.text ? null : 'Las contraseñas no coinciden.';
    });
    if (_errorClave != null || _errorRepetida != null) return;
    final guardada = await _intentar(
      () => ref.read(apiProvider).post('/auth/restablecer-clave', {'permiso': _permiso, 'clave_nueva': _clave.text}),
      alFallar: (e) {
        _error = e.mensaje;
        // El permiso vence a los 10 minutos: hay que empezar de nuevo.
        if (e.codigo == 400 && e.mensaje.contains('terminó')) _paso = _Paso.correo;
      },
    );
    if (!guardada || !mounted) return;
    TextInput.finishAutofillContext();
    setState(() => _paso = _Paso.listo);
  }

  void _irALogin() => context.pop(_correoEscrito);

  @override
  Widget build(BuildContext context) => MarcoAcceso(
    alVolver: _paso == _Paso.listo ? null : _irALogin,
    pie: _paso == _Paso.correo || _paso == _Paso.codigo
        ? const Soporte('¿Ya no tienes acceso a tu correo? Contacta a soporte')
        : null,
    children: switch (_paso) {
      _Paso.correo => _pasoCorreo(),
      _Paso.codigo => _pasoCodigo(),
      _Paso.clave => _pasoClave(),
      _Paso.listo => [
        const ResultadoAcceso(icono: 'checkbox-circle-fill', nombre: 'Tu contraseña se actualizó.', exito: true),
        Boton('Iniciar sesión', alTocar: _irALogin),
      ],
    },
  );

  List<Widget> _pasoCorreo() => [
    const TituloAcceso('Recupera tu contraseña', 'Te enviaremos un código para crear una nueva.'),
    if (_error != null) Aviso(TipoAviso.error, _error!),
    Campo(
      'Correo electrónico',
      control: _correo,
      pista: 'nombre@empresa.com',
      icono: 'mail-line',
      teclado: TextInputType.emailAddress,
      autocompletar: const [AutofillHints.username],
      error: _errorCorreo,
      alEnviar: (_) => _enviarCodigo(),
    ),
    Boton(_ocupado ? 'Enviando…' : 'Enviar código', ocupado: _ocupado, alTocar: _enviarCodigo),
  ];

  List<Widget> _pasoCodigo() {
    final segundos = _segundosParaReenviar;
    return [
      TituloAcceso(
        'Escribe el código',
        'Si el correo está registrado, recibirás un código de 6 dígitos.',
        destacado: _correoEscrito,
      ),
      if (_error != null) Aviso(TipoAviso.error, _error!),
      _CasillasCodigo(control: _codigo, conError: _error != null, alCambiar: () => setState(() => _error = null)),
      Boton('Continuar', ocupado: _ocupado, alTocar: _codigo.text.length == 6 ? _verificar : null),
      Column(
        children: [
          if (_enviosRecientes.length >= _maximoEnvios)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Si no te llega, espera una hora o contacta a soporte.',
                textAlign: TextAlign.center,
                style: apagado(15),
              ),
            )
          else if (segundos > 0)
            SizedBox(
              height: 48,
              child: Center(
                child: Text(
                  'Reenviar código en ${segundos ~/ 60}:${'${segundos % 60}'.padLeft(2, '0')}',
                  style: apagado(15),
                ),
              ),
            )
          else
            Boton('Reenviar código', tipo: TipoBoton.texto, alTocar: _ocupado ? null : _enviarCodigo),
          Boton(
            'Cambiar correo',
            tipo: TipoBoton.texto,
            alTocar: () => setState(() {
              _error = null;
              _paso = _Paso.correo;
            }),
          ),
        ],
      ),
    ];
  }

  List<Widget> _pasoClave() => [
    const TituloAcceso('Contraseña nueva', 'Al guardarla se cerrarán tus demás sesiones.'),
    if (_error != null) Aviso(TipoAviso.error, _error!),
    Campo(
      'Contraseña nueva',
      control: _clave,
      icono: 'lock-line',
      clave: true,
      ayuda: 'Mínimo 8 caracteres',
      autocompletar: const [AutofillHints.newPassword],
      error: _errorClave,
    ),
    Campo(
      'Repetir contraseña',
      control: _repetida,
      icono: 'lock-line',
      clave: true,
      autocompletar: const [AutofillHints.newPassword],
      error: _errorRepetida,
      alEnviar: (_) => _guardar(),
    ),
    Boton(_ocupado ? 'Guardando…' : 'Guardar contraseña', ocupado: _ocupado, alTocar: _guardar),
  ];
}

/// Seis casillas sobre un solo campo invisible: así se puede pegar el código completo.
class _CasillasCodigo extends StatefulWidget {
  const _CasillasCodigo({required this.control, required this.conError, required this.alCambiar});

  final TextEditingController control;
  final bool conError;
  final VoidCallback alCambiar;

  @override
  State<_CasillasCodigo> createState() => _CasillasCodigoState();
}

class _CasillasCodigoState extends State<_CasillasCodigo> {
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final codigo = widget.control.text;
    return Stack(
      children: [
        ExcludeSemantics(
          child: Row(
            spacing: 8,
            children: [
              for (var i = 0; i < 6; i++)
                Expanded(
                  child: Container(
                    height: 60,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colores.tarjeta,
                      borderRadius: BorderRadius.circular(9),
                      border: widget.conError
                          ? Border.all(color: Colores.error, width: 2)
                          : _foco.hasFocus && i == codigo.length.clamp(0, 5)
                          ? Border.all(color: Colores.enlace, width: 2)
                          : Border.all(color: Colores.bordeCampo),
                    ),
                    child: Text(
                      i < codigo.length ? codigo[i] : '',
                      textScaler: TextScaler.noScaling,
                      style: titulo(24),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Positioned.fill(
          child: Semantics(
            label: 'Código de 6 dígitos',
            child: TextField(
              controller: widget.control,
              focusNode: _foco,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (_) => widget.alCambiar(),
              showCursor: false,
              style: const TextStyle(color: Colors.transparent, fontSize: 24),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
        ),
      ],
    );
  }
}
