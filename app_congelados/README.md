# app_congelados

App Flutter del Proyecto 1 (Tópicos Web y Móvil). Consume el backend Django de
`../frescos`: catálogo → detalle → carrito → datos de entrega → resultado
(cadena de frío, confianza, corrección de reglas, ranking, descartados, slot de
entrega, plan, proceso y folio) → consulta por folio.

- Estado: `provider` (`Config` con la URL del servidor y `Carrito`) +
  `setState`/`FutureBuilder` para carga y errores de cada pantalla.
- `lib/services/api_service.dart` es el único archivo que usa `http`
  (timeout de 10 s; maneja `SocketException`, `TimeoutException` y los
  `"error"` 400/404 del backend).
- La URL por defecto es `http://10.0.2.2:8000` (emulador); se cambia en Ajustes.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

Instrucciones completas en `../frescos/README.md`.
