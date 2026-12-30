import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'boton.dart';
import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

const _radio = BorderRadius.all(Radius.circular(9));

/// Etiqueta arriba, contenido en medio y error o ayuda debajo.
class _Marco extends StatelessWidget {
  const _Marco({
    required this.etiqueta,
    required this.oculta,
    required this.error,
    required this.ayuda,
    required this.child,
  });

  final String etiqueta;
  final bool oculta;
  final String? error;
  final String? ayuda;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      if (!oculta)
        ExcludeSemantics(
          child: Text(etiqueta, style: texto(14, peso: negrita)),
        ),
      child,
      if (error != null) MensajeError(error!),
      if (ayuda != null && error == null) Text(ayuda!, style: apagado(13)),
    ],
  );
}

/// Texto rojo con icono que va bajo un campo.
class MensajeError extends StatelessWidget {
  const MensajeError(this.mensaje, {super.key});

  final String mensaje;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      spacing: 6,
      children: [
        const Icono('error-warning-fill', tamano: 16, color: Colores.error),
        Expanded(
          child: Text(
            mensaje,
            style: texto(13, color: Colores.error, peso: media),
          ),
        ),
      ],
    ),
  );
}

/// Campo de texto.
class Campo extends StatefulWidget {
  const Campo(
    this.etiqueta, {
    super.key,
    this.control,
    this.pista,
    this.icono,
    this.error,
    this.ayuda,
    this.etiquetaOculta = false,
    this.clave = false,
    this.variasLineas = false,
    this.bloqueado = false,
    this.teclado,
    this.formatos,
    this.maximo,
    this.derecha,
    this.alCambiar,
    this.alEnviar,
    this.accion,
    this.autocompletar,
    this.foco,
    this.identificador,
  });

  final String etiqueta;
  final TextEditingController? control;
  final String? pista;
  final String? icono;
  final String? error;
  final String? ayuda;
  final bool etiquetaOculta;

  /// Contraseña: oculta el texto y agrega el botón para mostrarlo.
  final bool clave;
  final bool variasLineas;
  final bool bloqueado;
  final TextInputType? teclado;
  final List<TextInputFormatter>? formatos;
  final int? maximo;
  final Widget? derecha;
  final ValueChanged<String>? alCambiar;
  final ValueChanged<String>? alEnviar;
  final TextInputAction? accion;
  final Iterable<String>? autocompletar;
  final FocusNode? foco;

  /// Nombre fijo para las pruebas con Maestro. No se lee en voz alta.
  final String? identificador;

  @override
  State<Campo> createState() => _CampoState();
}

class _CampoState extends State<Campo> {
  late bool _oculto = widget.clave;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final borde = OutlineInputBorder(
      borderRadius: _radio,
      borderSide: w.error != null
          ? const BorderSide(color: Colores.error, width: 2)
          : const BorderSide(color: Colores.bordeCampo),
    );
    final derecha = w.clave
        ? BotonIcono(
            _oculto ? 'eye-off-line' : 'eye-line',
            _oculto ? 'Mostrar contraseña' : 'Ocultar contraseña',
            color: Colores.texto2,
            tamano: 22,
            alTocar: () => setState(() => _oculto = !_oculto),
          )
        : w.derecha;

    return _Marco(
      etiqueta: w.etiqueta,
      oculta: w.etiquetaOculta,
      error: w.error,
      ayuda: w.ayuda,
      child: Semantics(
        identifier: w.identificador,
        label: w.etiqueta,
        child: TextField(
          controller: w.control,
          focusNode: w.foco,
          enabled: !w.bloqueado,
          obscureText: _oculto,
          autocorrect: !w.clave,
          enableSuggestions: !w.clave,
          keyboardType: w.teclado ?? (w.variasLineas ? TextInputType.multiline : null),
          textInputAction: w.accion,
          inputFormatters: [...?w.formatos, if (w.maximo != null) LengthLimitingTextInputFormatter(w.maximo)],
          autofillHints: w.autocompletar,
          minLines: w.variasLineas ? 2 : 1,
          maxLines: w.variasLineas ? 4 : 1,
          onChanged: w.alCambiar,
          onSubmitted: w.alEnviar,
          style: texto(16),
          cursorColor: Colores.enlace,
          decoration: InputDecoration(
            hintText: w.pista,
            hintStyle: apagado(16),
            hintMaxLines: w.variasLineas ? 2 : 1,
            filled: true,
            fillColor: w.bloqueado ? Colores.campoBloqueado : Colores.tarjeta,
            isDense: true,
            // Flutter suma 4 a cada lado: quedan los 14 del diseño.
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
            prefixIcon: w.icono == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 14, right: 6),
                    child: Icono(w.icono!, tamano: 20, color: Colores.texto2),
                  ),
            prefixIconConstraints: const BoxConstraints(minHeight: 52),
            suffixIcon: derecha,
            suffixIconConstraints: const BoxConstraints(minHeight: 48),
            constraints: const BoxConstraints(minHeight: 52),
            enabledBorder: borde,
            disabledBorder: borde,
            focusedBorder: borde.copyWith(
              borderSide: BorderSide(color: w.error != null ? Colores.error : Colores.enlace, width: 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// Campo que no se escribe: al tocarlo se abre una lista, una fecha u otra pantalla.
class CampoLista extends StatelessWidget {
  const CampoLista(
    this.etiqueta, {
    super.key,
    required this.valor,
    required this.alTocar,
    this.pista = 'Seleccione…',
    this.icono,
    this.error,
    this.ayuda,
    this.flecha = 'arrow-down-s-line',
  });

  final String etiqueta;
  final String? valor;
  final VoidCallback? alTocar;
  final String pista;
  final String? icono;
  final String? error;
  final String? ayuda;

  /// `null` no dibuja flecha (campos de fecha y hora).
  final String? flecha;

  @override
  Widget build(BuildContext context) {
    final vacio = valor == null || valor!.isEmpty;
    return _Marco(
      etiqueta: etiqueta,
      oculta: false,
      error: error,
      ayuda: ayuda,
      child: Semantics(
        container: true,
        button: true,
        enabled: alTocar != null,
        label: etiqueta,
        value: vacio ? pista : valor,
        excludeSemantics: true,
        onTap: alTocar,
        child: Material(
          color: alTocar == null ? Colores.campoBloqueado : Colores.tarjeta,
          shape: RoundedRectangleBorder(
            borderRadius: _radio,
            side: error != null
                ? const BorderSide(color: Colores.error, width: 2)
                : const BorderSide(color: Colores.bordeCampo),
          ),
          child: InkWell(
            borderRadius: _radio,
            onTap: alTocar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  spacing: 10,
                  children: [
                    if (icono != null) Icono(icono!, tamano: 20, color: Colores.texto2),
                    Expanded(
                      child: Text(
                        vacio ? pista : valor!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vacio ? apagado(16) : texto(16),
                      ),
                    ),
                    if (flecha != null) Icono(flecha!, color: Colores.texto2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Calendario del sistema. Devuelve `null` si se cancela.
Future<DateTime?> elegirFecha(BuildContext context, DateTime actual) => showDatePicker(
  context: context,
  initialDate: actual,
  firstDate: DateTime(2020),
  lastDate: DateTime(DateTime.now().year + 1, 12, 31),
);

/// Reloj del sistema, en formato de 24 horas como lo pide Hacienda.
Future<TimeOfDay?> elegirHora(BuildContext context, TimeOfDay actual) => showTimePicker(
  context: context,
  initialTime: actual,
  builder: (context, reloj) =>
      MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: reloj!),
);
