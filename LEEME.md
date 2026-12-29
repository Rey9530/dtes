# HelixSYS ERP para Android

App de uso diario: vender, facturas, clientes y cuentas por cobrar. El alcance, el diseño y la API están en `../docs-app-movil/README.md`.

## Ejecutar

1. Servidor local: `herramientas/servidor-local.sh`. Bloquea cualquier conexión a producción y guarda los correos en un archivo.
2. App: `flutter run`. En depuración usa `http://10.0.2.2:3001`, que es el equipo visto desde el emulador.
3. En un teléfono real: `flutter run --dart-define=API_URL=http://IP-DEL-EQUIPO:3001`.

La versión de lanzamiento siempre usa `https://dtes-bk.helixsys.dev`.

## Estructura

| Carpeta | Contenido |
|---|---|
| `lib/rutas.dart` | Todas las pantallas y quién puede entrar |
| `lib/nucleo/` | Conexión con la API, errores, sesión y formatos |
| `lib/diseno/` | Colores, textos y componentes |
| `lib/modulos/` | Una carpeta por módulo, con sus pantallas y su acceso a la API |
| `test/` | Las mismas carpetas; `test/apoyo/` simula el servidor |

## Probar

```bash
flutter analyze
flutter test
CAPTURAS=/tmp/capturas flutter test   # además guarda imágenes para compararlas con docs-app-movil/diseno/vistas
```

Las pruebas a mano, con el servidor local y Hacienda de pruebas, están en `../docs-app-movil/10-guia-pruebas.md`.

## Compilar para Google Play

1. Crear la clave de firma una sola vez y **guardar copia**; sin ella no se puede actualizar la app:
   `keytool -genkey -v -keystore ~/helixsys-play.jks -keyalg RSA -keysize 2048 -validity 10000 -alias helixsys`
2. Crear `android/key.properties`, que git ignora:
   ```
   storeFile=/ruta/completa/helixsys-play.jks
   storePassword=…
   keyAlias=helixsys
   keyPassword=…
   ```
3. Subir el número de `version` en `pubspec.yaml` y ejecutar `flutter build appbundle`.
4. Textos, imágenes y pasos de la tienda: `tienda/ficha.md`.
