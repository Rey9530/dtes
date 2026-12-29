import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../nucleo/formatos.dart';
import 'datos_facturas.dart';

/// Enlace de la consulta pública de Hacienda; `null` si el documento no es electrónico.
String? enlaceConsulta(Factura f) {
  final i = f.dte?['identificacion'];
  if (i == null) return null;
  return 'https://admin.factura.gob.sv/consultaPublica'
      '?ambiente=${i['ambiente']}&codGen=${i['codigoGeneracion']}&fechaEmi=${i['fecEmi']}';
}

/// Ticket de 80 mm con los mismos datos que el de la web.
Future<Uint8List> generarTicket(Factura f, {required String empresa}) async {
  final normal = pw.Font.ttf(await rootBundle.load('assets/fuentes/Inter-500.ttf'));
  final negrita = pw.Font.ttf(await rootBundle.load('assets/fuentes/Inter-600.ttf'));
  final emisor = f.dte?['emisor'] as Map? ?? const {};
  final receptor = f.dte?['receptor'] as Map? ?? const {};
  final identificacion = f.dte?['identificacion'] as Map? ?? const {};
  final resumen = f.dte?['resumen'] as Map? ?? const {};
  final enlace = enlaceConsulta(f);

  pw.Widget dato(String nombre, dynamic valor) => aTexto(valor).isEmpty
      ? pw.SizedBox()
      : pw.RichText(
          text: pw.TextSpan(
            style: pw.TextStyle(font: normal, fontSize: 8, lineSpacing: 1),
            children: [
              pw.TextSpan(
                text: '$nombre: ',
                style: pw.TextStyle(font: negrita),
              ),
              pw.TextSpan(text: aTexto(valor)),
            ],
          ),
        );
  pw.Widget monto(String nombre, double valor, {bool grande = false}) => pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      for (final t in [nombre, dinero(valor)])
        pw.Text(t, style: grande ? pw.TextStyle(font: negrita, fontSize: 11) : null),
    ],
  );
  pw.Widget celda(String t, {bool derecha = false, pw.Font? fuente}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 1.5, horizontal: 1),
    child: pw.Text(
      t,
      textAlign: derecha ? pw.TextAlign.right : null,
      style: pw.TextStyle(font: fuente),
    ),
  );
  final linea = pw.Divider(height: 10, thickness: 0.6, borderStyle: pw.BorderStyle.dashed);

  final documento = pw.Document(title: '${f.tipo} ${f.numero}')
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80.copyWith(
          marginLeft: 4 * PdfPageFormat.mm,
          marginRight: 4 * PdfPageFormat.mm,
          marginTop: 4 * PdfPageFormat.mm,
          marginBottom: 8 * PdfPageFormat.mm,
        ),
        theme: pw.ThemeData(defaultTextStyle: pw.TextStyle(font: normal, fontSize: 8, lineSpacing: 1)),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Text(
              aTexto(emisor['nombreComercial']).isEmpty ? empresa : aTexto(emisor['nombreComercial']),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: negrita, fontSize: 12),
            ),
            pw.Text(
              (f.tipo == 'Crédito fiscal' ? 'Comprobante de crédito fiscal' : f.tipo).toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: negrita, fontSize: 9),
            ),
            if (f.anulada)
              pw.Text(
                'ANULADA',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(font: negrita, fontSize: 12),
              ),
            pw.SizedBox(height: 4),
            dato('Actividad', emisor['descActividad']),
            dato('Dirección', emisor['direccion']?['complemento']),
            dato('Tel', emisor['telefono']),
            dato('NIT', emisor['nit']),
            dato('NRC', emisor['nrc']),
            dato('Correo', emisor['correo']),
            linea,
            if (enlace == null) dato('Número', f.numero),
            dato('Núm. Control', f.numeroControl),
            dato('Código Gen', f.codigoGeneracion),
            dato('Modelo', identificacion['tipoModelo']),
            dato('Operación', identificacion['tipoOperacion']),
            if (f.fecha != null) dato('Fecha y hora', fechaHora(f.fecha!)),
            dato('Sello Recibido', f.sello),
            linea,
            dato('Cliente', f.cliente),
            dato('NIT', f.nit),
            dato('NRC', f.nrc),
            dato('Comercial', receptor['nombreComercial']),
            dato('Tel', receptor['telefono']),
            dato('Correo', receptor['correo']),
            dato('Dir', receptor['direccion']?['complemento']),
            linea,
            pw.Table(
              columnWidths: const {
                0: pw.FlexColumnWidth(5),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(3),
                3: pw.FlexColumnWidth(3),
              },
              children: [
                pw.TableRow(
                  children: [
                    for (final (i, t) in const ['Desc', 'Cant', 'P.Unit', 'Total'].indexed)
                      celda(t, derecha: i > 0, fuente: negrita),
                  ],
                ),
                for (final l in f.lineas)
                  pw.TableRow(
                    children: [
                      celda(l.nombre),
                      celda(cantidadLegible(l.cantidad), derecha: true),
                      celda(dinero(l.precio), derecha: true),
                      celda(dinero(l.total), derecha: true),
                    ],
                  ),
              ],
            ),
            linea,
            monto('Subtotal', f.subtotal),
            if (!f.ivaIncluido && f.iva > 0) monto('IVA', f.iva),
            if (f.percepcion > 0) monto('IVA percibido', f.percepcion),
            if (f.retencion > 0) monto('IVA retenido', -f.retencion),
            if (f.renta > 0) monto('Renta retenida', -f.renta),
            monto('Total a Pagar', f.total, grande: true),
            dato('Son', resumen['totalLetras']),
            if (enlace != null)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 10),
                child: pw.Center(
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: enlace,
                    drawText: false,
                    width: 100,
                    height: 100,
                  ),
                ),
              )
            else
              pw.SizedBox(height: 8),
            pw.Text(
              '*** GRACIAS POR SU COMPRA ***',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(font: negrita),
            ),
          ],
        ),
      ),
    );
  return documento.save();
}
