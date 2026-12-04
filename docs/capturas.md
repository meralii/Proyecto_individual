# Capturas que hay que tomar

Antes: `python manage.py runserver 0.0.0.0:8000` corriendo, `loaddata productos`
hecho y un superusuario creado (`python manage.py createsuperuser`).

| # | Qué capturar | Dónde | Qué debe verse |
|---|--------------|-------|----------------|
| 1 | **Entradas (web)** | http://127.0.0.1:8000/cadena/ | Formulario con los 12 campos. |
| 2 | **Entradas (app)** | App → Carrito → *Datos de entrega* | Carrito con productos y los datos de entrega: dirección y tráfico (distancia, temperatura, hora y zona los calcula el servidor; se ven en la tarjeta *Entrega a* del resultado). |
| 3 | **Recomendación** | App → *Recomendar cadena de frío* | Chip de la cadena, barra de confianza y motivo. |
| 4 | **Reglas corrigiendo al modelo** | Web: botón *Ejemplo: lácteos (descarta hielo seco)*. App: carrito con *Leche entera*, 28 km, tráfico alto. | Aviso "El modelo prefería hielo seco; las reglas lo corrigieron porque…", ranking con barras tachadas y la lista de descartados con su razón. |
| 5 | **Segundo caso de reglas** | Web: botón *Ejemplo: mariscos + helado a 31 °C*. | Se descarta `hielera_gel` por el helado con calor, la bolsa no aguanta y queda `camion_refrigerado`. |
| 6 | **Slot de entrega** | Pantalla de resultado (app) o recuadro azul (web). | Texto "Hoy de HH:00 a HH:00". Para el caso de día siguiente: hora de salida 20 → recuadro ámbar "Mañana de 09:00 a 12:00". |
| 7 | **Proceso paso a paso** | Resultado (app, al final) o sección *Proceso* (web). | Los pasos 1 a 6. |
| 8 | **Registro en el admin** | http://127.0.0.1:8000/admin/cadena/pedido/ | Lista de pedidos con folio, cadena, preferido por modelo, confianza, corregido por reglas y slot. Abrir uno para ver `entradas`, `ranking`, `descartados` y `plan`. |
| 9 | **Catálogo en el admin** | http://127.0.0.1:8000/admin/cadena/producto/ | Los 20 productos del fixture. |
| 10 | **Folio** | App → resultado (tarjeta *Folio del pedido*) y luego encabezado → *Mis folios* → tocar el pedido. | El mismo pedido recuperado con su folio. |
| 11 | **Errores** | App con el servidor apagado; y `curl` con un campo faltante. | Mensaje "No se pudo conectar…" o "El servidor no respondió en 10 s…" con botón *Reintentar*; JSON `{"error": "faltan campos", "campos": [...]}` con 400. |
| 12 | **Pruebas** | Terminal | `python manage.py test cadena` (23 OK), `flutter analyze` (No issues) y `flutter test` (All tests passed). |
| 13 | **Entrenamiento** | Terminal | `value_counts` de `generar_dataset.py` y `classification_report` de `entrenar_arbol.py`. |

## Proyecto 2 — chat del asistente

Reinicia Django después de entrenar (`obtener_asistente()` carga los modelos una vez).

| # | Qué capturar | Dónde | Qué debe verse |
|---|--------------|-------|----------------|
| 14 | **Saludo** | App → botón *Asistente* → «Hola» | Respuesta de bienvenida, `Intención: saludo` y chips de sugerencias. |
| 15 | **Consulta con folio** | Haz un pedido, copia el folio y escribe «dónde está mi pedido FOLIO». | Tarjeta con folio, chip de cadena y slot; botón *Ver pedido FOLIO* que abre la consulta. |
| 16 | **¿Por qué me salió X?** | «por qué mi pedido FOLIO va en …» con un folio corregido por reglas. | Explicación con la cadena preferida por el modelo y la razón del descarte (leída del pedido). |
| 17 | **Pregunta del dominio** | «¿a qué hora entregan?» o «¿qué hago si llega derretido?» | Párrafo del corpus y la línea *Fuente: …*. |
| 18 | **Pregunta de cadena** | «¿qué cadena me conviene para helado?» | Texto del manual y botón *Ir al carrito para recomendar*. |
| 19 | **Productos** | «¿tienen camarón?» | Filas de producto tocables (abren el detalle). |
| 20 | **Fuera de dominio** | «receta de pastel» | `Intención: no_se` y la respuesta que reencauza. |
| 21 | **Sin servidor** | Apaga Django y manda un mensaje. | Globo rojo *Sin respuesta del servidor* con *Reintentar*. |
| 23 | **Mis folios** | Encabezado → *Mis folios* (después de hacer un par de pedidos). | Tarjetas con folio, cadena, fecha, slot y productos; botones de copiar y quitar. |
| 24 | **Folio desde el chat** | Chat → «¿dónde está mi pedido?» | Chips *Tus folios recientes*; al tocar uno, el asistente responde con ese pedido. |
| 22 | **Entrenamiento** | Terminal: `python entrenar_asistente.py` | Exactitud, validación cruzada, `classification_report` y matriz de confusión. |
