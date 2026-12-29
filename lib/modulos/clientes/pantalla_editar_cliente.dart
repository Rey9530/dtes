import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/sesion.dart';
import 'datos_clientes.dart';
import 'formulario_cliente.dart';

/// Crear o editar un cliente en cinco pasos. Al guardar devuelve el cliente como lo usa la venta.
class PantallaEditarCliente extends ConsumerStatefulWidget {
  const PantallaEditarCliente({super.key, this.id, this.inicio = PasoCliente.identificacion});

  /// `null` para crear.
  final int? id;

  /// Desde una venta se abre directamente en Crédito.
  final PasoCliente inicio;

  @override
  ConsumerState<PantallaEditarCliente> createState() => _PantallaEditarClienteState();
}

class _PantallaEditarClienteState extends ConsumerState<PantallaEditarCliente> {
  late PasoCliente _paso = widget.inicio;
  FormularioCliente? _formulario;

  /// Ya se intentó avanzar o guardar: se marcan los errores.
  bool _validado = false;
  bool _guardando = false;
  String? _fallo;

  @override
  void initState() {
    super.initState();
    if (widget.id == null) _formulario = FormularioCliente(null);
  }

  @override
  void dispose() {
    _formulario?.cerrar();
    super.dispose();
  }

  void _ir(PasoCliente paso) => setState(() {
    _paso = paso;
    _validado = false;
    _fallo = null;
  });

  void _volver() {
    if (_guardando) return;
    if (_paso == widget.inicio || _paso.index == 0) return context.pop();
    _ir(PasoCliente.values[_paso.index - 1]);
  }

  void _continuar() {
    FocusScope.of(context).unfocus();
    if (!_formulario!.esValido(_paso)) return setState(() => _validado = true);
    _ir(PasoCliente.values[_paso.index + 1]);
  }

  Future<void> _guardar() async {
    FocusScope.of(context).unfocus();
    final f = _formulario!;
    if (f.primerPasoInvalido case final paso?) {
      return setState(() {
        _paso = paso;
        _validado = true;
        _fallo = null;
      });
    }
    setState(() {
      _guardando = true;
      _fallo = null;
    });
    try {
      final guardado = await ref.read(servicioClientesProvider).guardar(widget.id, f.paraEnviar());
      if (!mounted) return;
      final actividades = ref.read(catalogosClienteProvider).value?.actividades ?? const [];
      final actividad = actividades.where((a) => a.$1 == f.idActividad).firstOrNull?.$2;
      mostrarAvisoBreve(context, 'Cliente guardado');
      ref.read(cambiosProvider.notifier).avisar();
      context.pop<Map<String, dynamic>>({
        ...guardado,
        // El servidor no los devuelve al guardar y la factura los necesita.
        'credito': f.conCredito ? 1 : 0,
        'retencion': f.retiene,
        if (actividad != null) 'DTEActividadEconomica': {'nombre': actividad},
      });
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _fallo = e.esDeConexion && e.dudoso
            ? 'No recibimos respuesta. Revisa en Clientes si ya se guardó antes de repetir.'
            : e.mensaje;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final esNuevo = widget.id == null;
    if (!esNuevo && _formulario == null) {
      final cliente = ref.watch(clienteProvider(widget.id!));
      if (!cliente.hasValue) return _cargando(cliente);
      _formulario = FormularioCliente(cliente.requireValue);
    }
    final f = _formulario!;
    final primero = _paso == widget.inicio && _paso.index == 0;
    final ultimo = _paso == PasoCliente.credito;
    return PopScope(
      canPop: _paso == widget.inicio && !_guardando,
      onPopInvokedWithResult: (salio, _) {
        if (!salio) _volver();
      },
      child: Pantalla(
        // Cada paso empieza arriba.
        key: ValueKey(_paso),
        separacion: 14,
        superior: Column(
          children: [
            BarraSuperior(
              esNuevo ? 'Nuevo cliente' : 'Editar cliente',
              detalle: esNuevo && primero ? null : f.nombre.text.trim(),
              cerrar: primero,
              rotuloVolver: primero ? 'Cancelar' : 'Atrás',
              alVolver: _volver,
            ),
            Pasos(nombres: [for (final p in PasoCliente.values) p.nombre], actual: _paso.index),
          ],
        ),
        inferior: BarraAccion(
          children: [
            if (ultimo || _guardando)
              Boton(
                _guardando
                    ? 'Guardando…'
                    : esNuevo
                    ? 'Guardar cliente'
                    : 'Actualizar',
                alto: 52,
                ocupado: _guardando,
                alTocar: _guardar,
              )
            else
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: Boton('Guardar', tipo: TipoBoton.secundario, alto: 52, alTocar: _guardar),
                  ),
                  Expanded(child: Boton('Continuar', alto: 52, alTocar: _continuar)),
                ],
              ),
          ],
        ),
        children: [
          if (_fallo != null) Aviso(TipoAviso.error, 'No se pudo guardar el cliente', detalle: _fallo),
          ...switch (_paso) {
            PasoCliente.identificacion => _identificacion(f),
            PasoCliente.contacto => _contacto(f),
            PasoCliente.fiscal => _fiscal(f),
            PasoCliente.ubicacion => _ubicacion(f),
            PasoCliente.credito => _credito(f),
          },
        ],
      ),
    );
  }

  Widget _cargando(AsyncValue<Cliente> cliente) => Pantalla(
    superior: BarraSuperior('Editar cliente', cerrar: true, alVolver: context.pop),
    children: [
      if (cliente.hasError && !cliente.isLoading)
        Vacio.error(
          'No se pudo cargar el cliente',
          detalle: mensajeDe(cliente.error!),
          alReintentar: () => ref.invalidate(clienteProvider(widget.id!)),
        )
      else
        const Padding(
          padding: EdgeInsets.only(top: 80),
          child: Center(child: Girador(tamano: 32, color: Colores.enlace)),
        ),
    ],
  );

  Widget _texto(
    String etiqueta,
    TextEditingController control,
    String pista, {
    String? error,
    String? ayuda,
    String? icono,
    TextInputType? teclado,
    bool variasLineas = false,
  }) => Campo(
    etiqueta,
    // Sin clave, Flutter reutilizaría el campo de otro paso.
    key: ValueKey(etiqueta),
    control: control,
    pista: pista,
    icono: icono,
    teclado: teclado,
    variasLineas: variasLineas,
    ayuda: ayuda,
    error: _validado ? error : null,
    bloqueado: _guardando,
    accion: variasLineas ? null : TextInputAction.next,
    alCambiar: _validado ? (_) => setState(() {}) : null,
  );

  /// Campo que depende de los catálogos del servidor.
  Widget _lista(
    String etiqueta, {
    required String? Function(CatalogosCliente) valor,
    required Future<void> Function(CatalogosCliente) alTocar,
    String? ayuda,
    String flecha = 'arrow-down-s-line',
  }) {
    final catalogos = ref.watch(catalogosClienteProvider);
    final fallo = catalogos.hasError && !catalogos.isLoading;
    return CampoLista(
      etiqueta,
      valor: switch (catalogos.value) {
        final c? => valor(c),
        null => fallo ? null : 'Cargando…',
      },
      ayuda: ayuda,
      flecha: flecha,
      error: fallo ? '${mensajeDe(catalogos.error!)} Toca para reintentar.' : null,
      alTocar: switch (catalogos.value) {
        _ when _guardando => null,
        final c? => () async {
          FocusScope.of(context).unfocus();
          await alTocar(c);
          if (mounted) setState(() {});
        },
        null => fallo ? () => ref.invalidate(catalogosClienteProvider) : null,
      },
    );
  }

  static String? _nombre(List<(int, String)> lista, int id) => lista.where((e) => e.$1 == id).firstOrNull?.$2;

  static List<OpcionBusqueda<int>> _opciones(List<(int, String)> lista) => [
    for (final (id, nombre) in lista) (valor: id, rotulo: nombre, detalle: null),
  ];

  List<Widget> _identificacion(FormularioCliente f) => [
    _texto('Nombre o razón social *', f.nombre, 'Ingrese un nombre', error: f.errorNombre),
    _texto('Nombre comercial', f.nombreComercial, 'Ingrese un nombre comercial'),
    _lista(
      'Tipo de documento',
      valor: (c) => _nombre(c.documentos, f.idDocumento),
      alTocar: (c) async => f.idDocumento =
          await elegirOpcion(context, nombre: 'Tipo de documento', opciones: c.documentos, actual: f.idDocumento) ??
          f.idDocumento,
    ),
    _texto('No. de documento', f.documento, 'Número de documento'),
  ];

  List<Widget> _contacto(FormularioCliente f) => [
    _texto(
      'Correo',
      f.correo,
      'correo@ejemplo.com',
      icono: 'mail-line',
      teclado: TextInputType.emailAddress,
      error: f.errorCorreo,
    ),
    _texto(
      'Correos extras (notificaciones adicionales)',
      f.correosExtras,
      'correo@ejemplo.com;otro@ejemplo.com',
      variasLineas: true,
      teclado: TextInputType.emailAddress,
      ayuda: 'Hasta 10 correos separados por ;. También recibirán las facturas.',
      error: f.errorCorreosExtras,
    ),
    _texto('Teléfono', f.telefono, '0000-0000', teclado: TextInputType.phone),
    _texto('Contacto', f.contacto, 'Nombre del contacto'),
    _texto('Responsable receptor', f.responsable, 'Nombre de quien recibe'),
    _texto('Documento del responsable', f.documentoResponsable, 'DUI, NIT u otro documento'),
  ];

  List<Widget> _fiscal(FormularioCliente f) => [
    _lista(
      'Giro o actividad económica',
      flecha: 'arrow-right-s-line',
      valor: (c) => _nombre(c.actividades, f.idActividad),
      alTocar: (c) async => f.idActividad =
          await elegirBuscando(
            context,
            nombre: 'Actividad económica',
            pista: 'Buscar actividad',
            opciones: _opciones(c.actividades),
          ) ??
          f.idActividad,
    ),
    _texto('No. NRC', f.nrc, 'Número NRC'),
    _lista(
      'Tipo de cliente',
      valor: (c) => _nombre(c.tipos, f.idTipo),
      alTocar: (c) async => f.idTipo =
          await elegirOpcion(context, nombre: 'Tipo de cliente', opciones: c.tipos, actual: f.idTipo) ?? f.idTipo,
    ),
    _siNo('Retención 1%', f.retiene, (v) => f.retiene = v),
  ];

  List<Widget> _ubicacion(FormularioCliente f) {
    final municipios = f.idDepartamento == 0 ? null : ref.watch(municipiosProvider(f.idDepartamento));
    return [
      _lista(
        'País',
        valor: (c) => _nombre(c.paises, f.idPais),
        alTocar: (c) async => f.idPais =
            await elegirBuscando(context, nombre: 'País', pista: 'Buscar país', opciones: _opciones(c.paises)) ??
            f.idPais,
      ),
      _lista(
        'Distrito',
        ayuda: 'Al elegirlo se completan departamento y municipio.',
        valor: (c) => c.distritos.where((d) => d.id == f.idDistrito).firstOrNull?.nombre,
        alTocar: (c) async {
          final d = await elegirBuscando(
            context,
            nombre: 'Distrito',
            pista: 'Buscar distrito',
            opciones: [
              for (final d in c.distritos) (valor: d, rotulo: d.nombre, detalle: '${d.municipio} · ${d.departamento}'),
            ],
          );
          if (d != null) f.elegirDistrito(d);
        },
      ),
      _lista(
        'Departamento',
        valor: (c) => _nombre(c.departamentos, f.idDepartamento),
        alTocar: (c) async {
          final id = await elegirOpcion(
            context,
            nombre: 'Departamento',
            opciones: c.departamentos,
            actual: f.idDepartamento,
          );
          if (id != null) f.elegirDepartamento(id, c.distritos);
        },
      ),
      CampoLista(
        'Municipio',
        valor: f.municipio.isNotEmpty
            ? f.municipio
            : (municipios?.isLoading ?? false)
            ? 'Cargando…'
            : null,
        pista: municipios == null ? 'Elige antes el departamento' : 'Seleccione…',
        error: municipios != null && municipios.hasError && !municipios.isLoading
            ? '${mensajeDe(municipios.error!)} Toca para reintentar.'
            : null,
        alTocar: _guardando || municipios == null
            ? null
            : municipios.hasError
            ? () => ref.invalidate(municipiosProvider(f.idDepartamento))
            : municipios.hasValue
            ? () => _elegirMunicipio(f, municipios.requireValue)
            : null,
      ),
      _texto('Dirección', f.direccion, 'Ingrese la dirección'),
    ];
  }

  Future<void> _elegirMunicipio(FormularioCliente f, List<(int, String)> municipios) async {
    FocusScope.of(context).unfocus();
    final id = await elegirOpcion(context, nombre: 'Municipio', opciones: municipios, actual: f.idMunicipio);
    if (id == null || !mounted) return;
    final distritos = ref.read(catalogosClienteProvider).value?.distritos ?? const [];
    setState(() => f.elegirMunicipio(municipios.firstWhere((m) => m.$1 == id), distritos));
  }

  List<Widget> _credito(FormularioCliente f) => [
    _siNo('Crédito', f.conCredito, (v) => f.conCredito = v),
    if (f.conCredito) ...[
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Expanded(
            child: CampoNumero(
              'Días de crédito *',
              valor: f.dias,
              decimales: 0,
              bloqueado: _guardando,
              error: _validado ? f.errorDias : null,
              alCambiar: (v) => setState(() => f.dias = v),
            ),
          ),
          Expanded(
            child: CampoNumero(
              'Monto máximo',
              valor: f.montoMaximo,
              icono: 'money-dollar-circle-line',
              bloqueado: _guardando,
              alCambiar: (v) => setState(() => f.montoMaximo = v),
            ),
          ),
        ],
      ),
      Text(
        'Los días se proponen al facturar a crédito. Deje el monto en 0 para no limitar el crédito.',
        style: apagado(14),
      ),
    ] else
      Text('Con «No», este cliente no puede comprar a crédito.', style: apagado(14)),
    _texto('Nota', f.nota, 'Ingrese una nota', variasLineas: true, ayuda: 'Este texto se imprimirá en las facturas.'),
  ];

  Widget _siNo(String etiqueta, bool valor, ValueChanged<bool> cambiar) => GrupoOpciones<bool>(
    etiqueta: etiqueta,
    opciones: const [(false, 'No'), (true, 'Sí')],
    actual: valor,
    alElegir: _guardando ? null : (v) => setState(() => cambiar(v)),
  );
}
