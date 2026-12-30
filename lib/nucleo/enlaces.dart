import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre un enlace fuera de la app y avisa si el teléfono no puede.
Future<void> abrirEnlace(
  BuildContext context,
  String enlace, {
  String siFalla = 'No hay una aplicación para abrir este enlace.',
}) async {
  final abierto = await launchUrl(Uri.parse(enlace), mode: LaunchMode.externalApplication).onError((_, _) => false);
  if (!abierto && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(siFalla)));
  }
}
