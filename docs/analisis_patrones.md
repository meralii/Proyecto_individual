# Análisis de patrones de diseño

Proyecto: recomendador de cadena de frío (Django + SQLite + Flutter).
Rutas relativas a `proyecto-congelados/`.

## Backend (Django)

| Patrón | Dónde (archivo / símbolo) | Problema que evita |
|--------|---------------------------|--------------------|
| **Strategy** | `frescos/cadena/cadenas.py`: ABC `CadenaDeFrio` con `planear(pedido)` y las estrategias `BolsaTermica`, `HieleraGel`, `HieloSeco`, `CamionRefrigerado`. | Un `if cadena == ...` gigante en la vista para armar empaque, costo, indicación y extras. Cada cadena encapsula su propio plan (el camión, por ejemplo, agrega `temperatura_caja_c` sobrescribiendo `planear`). Agregar una quinta cadena es agregar una clase. |
| **Template Method** (extra) | `CadenaDeFrio.planear()` en `cadenas.py` define el esqueleto (minutos, margen, slot) y llama al paso abstracto `costo_extra()`. | Repetir en cada estrategia el cálculo de minutos, margen y slot; solo cambia lo que de verdad es distinto. |
| **Factory** | `cadenas.py`: diccionario `CADENAS` + `crear_cadena(nombre)`. | Que la vista importe y conozca las cuatro clases. La vista solo hace `crear_cadena(resultado.cadena).planear(entradas)`. |
| **Adapter** | `frescos/cadena/recomendador.py`: `RecomendadorSklearn` implementa la interfaz `RecomendadorIA` (`sugerir`, `explicar`) envolviendo el `Pipeline` de scikit-learn. | Que la vista dependa de detalles de sklearn (`DataFrame` con columnas en orden, `predict_proba`, `classes_`). Si mañana el modelo es otro (red, servicio remoto) solo cambia el adaptador. |
| **Caché / Singleton** | `recomendador.py`: `@lru_cache(maxsize=8)` sobre `obtener_recomendador(clave)`. | Cargar el `.joblib` desde disco en cada petición. Se crea **una** instancia por modelo y por proceso; funciona como singleton por clave sin variables globales manuales. |
| **DTO** | `recomendador.py`: dataclasses `Sugerencia` (inmutable, `frozen=True`) y `ResultadoRecomendacion` (con `confianza` y `a_dict()`). | Pasar diccionarios sueltos entre capas sin contrato. El DTO fija qué campos viajan del recomendador a la vista y se serializa con `asdict`. |
| **Front Controller** | `frescos/urls.py` (`ROOT_URLCONF`) → `include("cadena.urls")` → `cadena/urls.py`, con la cadena de `MIDDLEWARE` en `frescos/settings.py` (incluye `CorsMiddleware`). | Que cada URL tenga su propio punto de entrada con su propio manejo de CORS, sesión o errores. Todas las peticiones entran por el mismo manejador de Django y se despachan a una vista. |
| **MVC / MTV** | **M**: `cadena/models.py` (`Producto`, `Pedido`). **T**: `cadena/templates/cadena/recomendar.html`. **V**: `cadena/views.py`. | Mezclar SQL, HTML y lógica de petición. La vista solo valida, orquesta (recomendador → estrategia → `Pedido.objects.create`) y responde JSON; las reglas no viven en la vista sino en `reglas.py`. |
| **Repository** | Backend: el ORM (`Producto.objects`, `Pedido.objects`) cumple el papel. No se creó una clase repositorio propia porque el manager de Django ya abstrae SQLite y añadir otra capa solo duplicaría `filter/get`. | Escribir SQL a mano en las vistas o atarse a SQLite. |
| **Adapter (servicios de ubicación)** | `frescos/cadena/ubicacion.py`: `GeocodificadorNominatim` (dirección → `Punto`), `RuteadorOSRM` (distancia por calle, con respaldo de haversine × 1.3) y `ClimaOpenMeteo` (temperatura de hoy a la hora de salida). `calcular_entrega()` los combina y devuelve el DTO `DatosCalculados`. Los servicios se pueden inyectar. | Atar la vista a URLs y formatos JSON de tres proveedores externos. Cambiar de proveedor o usar uno falso en pruebas solo toca la clase correspondiente. La vista `recomendar` solo hace `calcular_entrega(direccion)` y rellena los 4 campos del modelo. |
| **Reglas como política separada** | `frescos/cadena/reglas.py`: `LIMITES`, `minutos_traslado`, `razon_imposible`, `es_posible`. | Que las restricciones del negocio dependan de lo que aprendió el modelo. El modelo sugiere y las reglas deciden; además `razon_imposible` devuelve el motivo concreto, que viaja en `descartados`. |

## App móvil (Flutter)

| Patrón | Dónde | Problema que evita |
|--------|-------|--------------------|
| **Repository** | `app_congelados/lib/services/api_service.dart`: `ApiService` es el **único** archivo que importa `package:http`. Expone `productos()`, `producto(id)`, `recomendar()`, `pedido(folio)` y traduce `TimeoutException` (10 s), `SocketException`, `ClientException` y las respuestas 400/404/503 a `ApiException` con el `"error"` del backend. | Que cada pantalla arme URLs, decodifique JSON o maneje códigos HTTP. Las pantallas solo ven objetos `Producto`/`Recomendacion` o un mensaje de error. Además permite probarlo con `MockClient` (`test/modelos_test.dart`). |
| **DTO / modelos** | `lib/models/producto.dart`, `lib/models/recomendacion.dart` (`Recomendacion`, `PlanEntrega`, `SlotEntrega`, `ItemRanking`, `Descartado`, `PasoProceso`) con `fromJson`. | Usar `Map<String, dynamic>` en la UI con claves escritas a mano en cada widget. |
| **Composición de UI** | `lib/widgets/`: `TarjetaProducto`, `ChipCadena` (color e ícono por cadena con `InfoCadena`), `TarjetaSlot`, `ListaProceso`, `VistaCargando`/`VistaError`/`BandaError`. `VistaRecomendacion` (en `screens/resultado_screen.dart`) se reutiliza tal cual en `ResultadoScreen` y `ConsultaFolioScreen`. | Copiar y pegar el mismo árbol de widgets en varias pantallas; un cambio visual se hace en un solo lugar. |
| **Navegación** | `lib/main.dart`: rutas con nombre en la clase `Rutas` (`/`, `/carrito`, `/ajustes`, `/asistente`, `/historial`). La consulta por folio ya no tiene ruta propia: se abre con `ConsultaFolioScreen(folioInicial:)` desde *Mis folios* o desde el chat. Las pantallas que reciben argumentos usan `Navigator.push(MaterialPageRoute(...))` (detalle, datos de entrega). `DatosEntregaScreen` usa `pushReplacement` hacia `ResultadoScreen` y ésta regresa con `popUntil(isFirst)`. | Strings de ruta regados por el código, y que el botón "atrás" desde el resultado vuelva al formulario y reenvíe el pedido (crearía otro folio). |
| **Manejo de estado (Provider + Observer)** | `main.dart`: `MultiProvider` con `ChangeNotifierProvider<Config>` (URL del servidor, guardada con `shared_preferences` en `lib/config.dart`), `ChangeNotifierProvider<Carrito>` (`lib/state/carrito.dart`) y `ProxyProvider<Config, ApiService>`, que reconstruye el repositorio cuando cambia la URL. El estado de carga/error de cada pantalla es local (`setState` o `FutureBuilder`). | Pasar el carrito y la URL por constructores de pantalla en pantalla. `ChangeNotifier` es un Observer: el catálogo y el badge del carrito se actualizan solos cuando cambia el carrito o la URL. |
| **Singleton** | No aplica en Flutter. `ApiService` **no** es singleton a propósito: `ProxyProvider` crea uno nuevo cuando cambia la URL, y en las pruebas se inyecta un `MockClient`. Un singleton global haría difícil ambas cosas. | — |
| **Thin client** | Toda la app: no hay reglas, modelo ni cálculo del slot en Dart; solo consume JSON. | Duplicar la lógica de negocio en dos lenguajes y que la app y el servidor decidan cosas distintas. |

## Patrones que no se usaron

- **Observer en el backend**: no hay señales (`post_save`) porque guardar el
  `Pedido` es un solo paso dentro de la vista y no dispara otros procesos.
- **Facade explícita**: la vista `recomendar` ya funciona como orquestador
  delgado; crear otra clase sería solo una capa más.

## Proyecto 2 — asistente del comprador

Lo que se agregó y qué patrón aplica (detalle del enfoque en `docs/asistente.md`).

### Backend

| Patrón | Dónde (archivo / símbolo) | Problema que evita |
|--------|---------------------------|--------------------|
| **Adapter** | `frescos/cadena/asistente.py`: `ClasificadorIntenciones` envuelve el `Pipeline` de `modelo_asistente.joblib` (`predict_proba`, `classes_`) y entrega un DTO `Intencion(etiqueta, confianza)`. `BuscadorCorpus` envuelve el índice de `corpus_asistente.joblib` (vectorizador + matriz dispersa) y entrega `Fragmento`. | Que la vista o el `Asistente` dependan del formato interno de scikit-learn. Si el clasificador se cambia por un LM chico, solo cambia el adaptador; el contrato `texto → intención → respuesta` sigue igual. |
| **Adapter (salida hacia la UI)** | `RespuestaAsistente.a_dict()` y `resumir_pedido()` en `asistente.py` traducen el `Pedido` y los chunks al JSON del chat (`intencion`, `respuesta`, `accion`, `pedido`, `productos`, `fuentes`). | Mandar a Flutter el `Pedido` completo o los nombres internos; la UI recibe solo lo que pinta. |
| **Inyección de dependencias** | `FuenteDatos` (ABC) en `asistente.py`; la implementa `DatosDesdeBase` en `cadena/views.py` con el ORM. | Que `asistente.py` importe consultas del ORM. El asistente se puede probar con una fuente falsa. |
| **Tabla de manejadores (Strategy por intención)** | `Asistente._manejadores` en `asistente.py`: `{"rastreo_folio": self._rastreo_folio, ...}`. | Un `if/elif` largo en la vista. Agregar una intención es agregar frases al dataset, reentrenar y escribir un método. |
| **Caché / Singleton** | `@lru_cache(maxsize=1)` en `obtener_asistente()`. | Cargar los dos `.joblib` en cada mensaje del chat. |
| **DTO** | `Intencion`, `Fragmento` (inmutables) y `RespuestaAsistente` en `asistente.py`. | Pasar diccionarios sueltos entre clasificador, buscador y vista. |
| **Vista delgada / Front Controller** | `views.asistente` (ruta `api/asistente/` en `cadena/urls.py`): valida JSON y longitud, obtiene el asistente y responde. No entrena ni decide la cadena. | Mezclar entrenamiento, reglas y HTTP en la vista. |

### App móvil

| Patrón | Dónde | Problema que evita |
|--------|-------|--------------------|
| **Repository** | `lib/services/api_service.dart`: nuevo método `preguntar(mensaje)`. Sigue siendo el único archivo con `http`; reutiliza el mismo manejo de timeout, sin red y errores 400/503. | Que el chat arme la URL o maneje `SocketException` por su cuenta. |
| **DTO** | `lib/models/asistente.dart`: `RespuestaAsistente`, `PedidoResumen`, `FuenteCorpus` con `fromJson`. | Leer `Map` con claves sueltas en los widgets. |
| **Estado (Provider + Observer)** | `lib/state/chat.dart`: `Chat extends ChangeNotifier` con la lista de `MensajeChat`, la bandera `enviando` y `reintentar()`. Se registra en `main.dart` junto a `Carrito`. | Que la conversación se pierda al ir al catálogo o a la consulta por folio y volver. |
| **Composición de UI / un solo producto** | `lib/screens/asistente_screen.dart`: globos, indicador *Escribiendo…*, globo de error con *Reintentar*, tarjeta de pedido (`ChipCadena`), filas de producto (`ImagenProducto`, `PrecioTienda`) y `_BotonAccion`, que abre las pantallas normales: `ConsultaFolioScreen(folioInicial:)`, `Rutas.carrito` o el catálogo. | Un chat aislado del resto de la app. El comprador puede preguntar al bot o usar las pantallas de siempre, y pasa de uno a otro. |
| **Navegación** | Nueva ruta `Rutas.asistente` en `main.dart`; acceso desde `EncabezadoTienda` (*Pregúntale al Asistente*) y el botón flotante del catálogo. | — |
| **Estado persistente local (historial de folios)** | `lib/state/historial_folios.dart`: `HistorialFolios extends ChangeNotifier` guarda hasta 50 `FolioGuardado` (folio, cadena, slot, resumen, fecha) con `shared_preferences`, como `Config`. Se llena desde `DatosEntregaScreen` al recomendar y desde `ConsultaFolioScreen` al encontrar un folio. Lo leen `HistorialFoliosScreen` (*Mis folios*, ruta `Rutas.historial`), los chips de recientes en la consulta y los chips del chat cuando el asistente pide el folio. | Que el comprador pierda su folio. No hay cuentas de usuario, así que el servidor no sabe qué pedidos son de quién; recordarlos en el dispositivo evita un endpoint que listaría los pedidos de todos. Solo se guarda el resumen: el detalle siempre se vuelve a pedir al backend. |

### Separación cliente / servidor

- `modelo_asistente.joblib`, `corpus_asistente.joblib` y `modelo_cadena.joblib`
  viven **solo** en `frescos/cadena/modelo/`. Flutter no los incluye ni
  conoce su formato: solo manda texto por HTTP y recibe JSON.
- Si se reentrena el asistente o se cambia un documento del corpus, se
  reinicia Django; la app no se recompila. Meter el índice o el modelo en
  el APK obligaría a publicar otra versión de la app por cada cambio de
  política y expondría material interno.

### Qué cambia en el cliente frente al backend

| Cliente (Flutter) | Backend (Django) |
|-------------------|------------------|
| Pantalla de chat, sugerencias, globos. | Endpoint `POST /cadena/api/asistente/`. |
| Estados de red: *Escribiendo…* mientras espera, globo rojo con *Reintentar* si hay timeout o no hay conexión, mensaje del 503 si faltan los modelos. | Carga única de los `.joblib` (`obtener_asistente`), clasificación, recuperación y consultas a SQLite. |
| Botones de acción que abren pantallas existentes. | Decide la `accion` según la intención. |
| Muestra la intención y la confianza que llegan. | Aplica los umbrales (`UMBRAL_CONFIANZA`, `UMBRAL_CORPUS`) para no adivinar. |

### Recomendador del dominio frente a asistente

| | Recomendador (Proyecto 1) | Asistente (Proyecto 2) |
|-|---------------------------|------------------------|
| Archivo | `cadena/recomendador.py` + `reglas.py` + `cadenas.py` | `cadena/asistente.py` |
| Modelo | `modelo_cadena.joblib` (árbol de decisión) | `modelo_asistente.joblib` (TF-IDF + regresión logística) y `corpus_asistente.joblib` |
| Entrada | Los 12 campos del pedido | Texto libre del comprador |
| Salida | Cadena de frío, ranking, descartados, plan y slot; **crea un `Pedido`** | Intención y respuesta; **solo lee** `Pedido` y `Producto` |
| Responsabilidad | **Decidir** la cadena | **Orientar**: consultar, explicar lo ya decidido, citar políticas y mandar al recomendador |

El asistente nunca escribe en la base ni produce una cadena nueva.
