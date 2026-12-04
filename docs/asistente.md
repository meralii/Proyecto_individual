# Proyecto 2 — Asistente del comprador

Matrícula 22121336 · mismo dominio del Proyecto 1 (cadena de frío para un súper
de congelados).

## Enfoque: híbrido (clasificador de intenciones + recuperación)

```
Flutter (AsistenteScreen)
   │  POST /cadena/api/asistente/  {"mensaje": "..."}
   ▼
Django  views.asistente
   │  obtener_asistente()  ← carga 2 .joblib una vez por proceso
   ▼
cadena/asistente.py
   1. ClasificadorIntenciones (modelo_asistente.joblib) → intención + confianza
   2. según la intención:
        rastreo_folio / por_que_cadena → Pedido en SQLite (DatosDesdeBase)
        buscar_producto                → Producto en SQLite
        pregunta_cadena / duda_tienda  → BuscadorCorpus (corpus_asistente.joblib)
        saludo / despedida / no_se     → plantilla
   3. RespuestaAsistente → JSON {intencion, confianza, respuesta, accion, …}
```

- **Por qué un clasificador y no un modelo de lenguaje:** corre en la
  máquina del salón en milisegundos, se entrena en segundos con scikit-learn
  (las mismas versiones del Proyecto 1) y su salida es una etiqueta que el
  código puede controlar. Un LM chico generaría texto que habría que vigilar
  para que no invente estados de pedido ni cadenas.
- **Por qué además recuperación:** las dudas de horarios, costos,
  devoluciones o cuidados no son datos vivos; viven en documentos de la
  tienda (`dataset-asistente/corpus/`). El asistente **cita** la sección
  recuperada (RAG extractivo) y dice la fuente; si ninguna sección se parece
  lo suficiente, contesta que no tiene el dato.

## Dataset y entrenamiento

| Archivo | Qué es |
|---------|--------|
| `dataset-asistente/generar_preguntas.py` | Frases escritas a mano por intención; los folios se rellenan al azar con el formato real (8 hex). Semilla 42. |
| `dataset-asistente/preguntas_comprador.csv` | 331 preguntas, 8 intenciones: `rastreo_folio` 71, `por_que_cadena` 53, `buscar_producto` 61, `duda_tienda` 33, `no_se` 31, `pregunta_cadena` 30, `saludo` 28, `despedida` 24. |
| `dataset-asistente/corpus/*.md` | 6 documentos, 29 chunks (una sección `##` = un chunk). Ver `corpus/LEEME.md`. |
| `dataset-asistente/entrenar_asistente.py` | Entrena el clasificador, arma el índice del corpus, imprime métricas y guarda los artefactos. |
| `dataset-asistente/metricas_asistente.txt` | Reporte de la última corrida. |
| `frescos/cadena/modelo/modelo_asistente.joblib` | Pipeline: TF-IDF de palabras (1-2) + TF-IDF de caracteres (2-4) → `LogisticRegression`. |
| `frescos/cadena/modelo/corpus_asistente.joblib` | Vectorizador TF-IDF + matriz + chunks del corpus. |

Para regenerarlos (PowerShell, desde `proyecto-congelados`):

```powershell
.\.venv\Scripts\Activate.ps1
cd dataset-asistente
python generar_preguntas.py
python entrenar_asistente.py
```

`entrenar_asistente.py` guarda directamente en `frescos/cadena/modelo/`
(se puede cambiar con `--salida`). Después hay que **reiniciar** Django para
que `obtener_asistente()` cargue los archivos nuevos.

### Métrica

Corrida actual (25 % de prueba estratificado, `random_state=42`):

- Exactitud: **0.795** (83 preguntas de prueba).
- Validación cruzada de 5 pliegues: **0.810 ± 0.060**.
- `rastreo_folio` (f1 0.97) y `por_que_cadena` (f1 1.00) son las más
  confiables, que son las que consultan datos vivos.
- La confusión más común es entre `pregunta_cadena` y `duda_tienda`: las dos
  hablan de envío y frío. El daño es bajo porque **ambas responden con el
  corpus**; la diferencia es que `pregunta_cadena` además manda al
  recomendador.
- El artefacto final se reentrena con las 331 preguntas.

Protecciones contra respuestas inventadas:

- Si la confianza de la intención es menor a 0.25 (`UMBRAL_CONFIANZA`), el
  asistente responde como `no_se`.
- **Recuperación:** antes de comparar, el texto se reduce a raíces. Se quitan los acentos y las palabras vacías («que», «mi», «puedo»…), y cada palabra se corta a sus primeras 4 letras. Así «hora» coincide con «horario» y «entregan» con «entrega». Es la función `raices()` de `entrenar_asistente.py`, y su equivalente `BuscadorCorpus._raices()` en el servidor. La lista de palabras vacías se guarda dentro de `corpus_asistente.joblib`, para que las dos procesen igual.
- Si ningún chunk supera 0.20 de similitud (`UMBRAL_CORPUS`), dice que no
  tiene el dato.
- **Exclusiones en la búsqueda de productos** (`_exclusiones` y `filtrar_productos` en `asistente.py`):
  - Frases como «soy alérgico a las verduras», «sin lactosa», «no como carne ni pescado» o «soy vegetariano» quitan del resultado los departamentos o productos mencionados.
  - La respuesta dice qué dejó fuera.
  - Si se habla de alergia, el asistente avisa que no tiene la lista de alérgenos y que hay que revisar la etiqueta.

## Por qué el asistente no inventa la decisión del recomendador

1. **El asistente no tiene acceso al modelo de cadenas.** `asistente.py` no
   importa `recomendador.py` ni `reglas.py`; su modelo solo distingue
   intenciones.
2. **«¿Por qué me salió X?» se contesta con lo guardado.** Con el folio,
   `_por_que_cadena` lee del `Pedido` lo que guardó el recomendador:
   - `cadena` y `preferido_por_modelo`;
   - `confianza` y `corregido_por_reglas`;
   - en `descartados`, cada cadena descartada con su razón.

   El asistente solo redacta esos datos. Sin folio, explica en general (con
   el corpus) y pide el folio.
3. **«¿Qué cadena me conviene?» se manda al recomendador.**
   `_pregunta_cadena` cita el manual de empaque y responde con
   `accion: "recomendar"`; la app muestra el botón *Ir al carrito para
   recomendar*. La única forma de obtener una cadena nueva sigue siendo
   `POST /cadena/api/recomendar/` (modelo + reglas + estrategia).

## Endpoint

`POST /cadena/api/asistente/` con `{"mensaje": "..."}` (también acepta
`"texto"`).

| Código | Cuándo |
|--------|--------|
| 200 | Respuesta normal. |
| 400 | Cuerpo que no es JSON, `mensaje` que no es texto, o mensaje de más de 500 caracteres. |
| 503 | Faltan los `.joblib`. |

```json
{
  "intencion": "rastreo_folio",
  "confianza": 0.83,
  "respuesta": "Tu pedido 3FA9C21B se registró el … Viaja en hielo seco …",
  "folio": "3FA9C21B",
  "accion": "consultar_folio",
  "pedido": {"folio": "3FA9C21B", "cadena": "hielo_seco", "cadena_nombre": "Hielo seco", "slot": "Hoy de 12:00 a 14:00", "...": "..."},
  "productos": [],
  "fuentes": [],
  "sugerencias": []
}
```

Valores de `accion` (la pantalla que la app puede abrir):

- `consultar_folio`
- `recomendar`
- `catalogo`
- `null`

```powershell
curl.exe -s -X POST -H "Content-Type: application/json" -d "{\"mensaje\":\"hola\"}" http://127.0.0.1:8000/cadena/api/asistente/
```
