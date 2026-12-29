# Ficha de Google Play

Borrador para copiar en Play Console. Falta que lo apruebe quien publica.

## Textos

**Nombre (máx. 30):** HelixSYS ERP

**Descripción breve (máx. 80):** Factura electrónica, clientes y cobros de tu empresa en El Salvador.

**Descripción completa:**

HelixSYS ERP lleva la facturación electrónica de tu empresa al teléfono. Usa la misma cuenta y los mismos datos que el sistema web de HelixSYS.

- Emite facturas y créditos fiscales electrónicos (DTE).
- Cobra en efectivo, tarjeta, cheque, transferencia, pago mixto o a crédito.
- Comparte o imprime el PDF y el ticket.
- Busca, reenvía y anula documentos.
- Corrige y reenvía los documentos que Hacienda rechazó.
- Crea y edita clientes, con su historial y su estado de cuenta.
- Registra abonos y pagos de las cuentas por cobrar.
- Revisa las ventas del día y del mes.

Necesitas una cuenta de empresa en HelixSYS. La app no crea cuentas.

HelixSYS no es una entidad del Gobierno ni representa al Ministerio de Hacienda.

Soporte: WhatsApp +503 6000 4443 y asistencia@helixsys.dev

## Imágenes

| Archivo | Uso |
|---|---|
| `../marca/icono-app-512.png` | Icono |
| `grafico-destacado-1024x500.png` | Gráfico destacado |
| `capturas/` | Capturas de teléfono, 1080 × 1920, con datos ficticios |

El icono usa un calco del isotipo, porque el original mide 150 px. Conviene rehacerlo con el SVG oficial.

## Respuestas para Play Console

| Apartado | Respuesta |
|---|---|
| Categoría | Empresa |
| Anuncios | No |
| Compras en la app | No |
| Público | Mayores de 18 años |
| Acceso | Restringido: hay que entregar a Google un usuario de prueba de una empresa en ambiente `00` |
| Permisos | Solo Internet |
| Creación de cuentas | No se crean en la app |

**Seguridad de los datos** (a confirmar con la política de privacidad):

- Recopila nombre, correo e identificador del usuario, y los datos de clientes, ventas y cobros que se registran.
- Se usan para el funcionamiento de la app. No hay publicidad ni analítica.
- Viajan cifrados. El servidor los envía a Hacienda y, por correo, al cliente.
- Falta indicar cómo se pide el borrado de los datos.

## Pasos para publicar

1. Publicar **antes** el servidor: el actual rechaza el ingreso desde la app, porque no conoce el campo `origen`. Ver `../../docs-app-movil/06-alcance-app.md`.
2. Crear la clave de firma y `android/key.properties`. Ver `../LEEME.md`.
3. `flutter build appbundle` y subir `build/app/outputs/bundle/release/app-release.aab`.
4. Completar la ficha, la política de privacidad y el usuario de prueba.
5. Empezar con una prueba cerrada. Comprobar en Play Console si la cuenta exige un mínimo de probadores antes de pasar a producción.
