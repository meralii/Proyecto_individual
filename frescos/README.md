# Frescos — cadena de frío con un modelo en Django

Proyecto 1 individual de Tópicos Web y Móvil (matrícula 22121336).
Dominio: congelados / abarrotes fríos.

Flujo: app Flutter o formulario HTML → `POST /cadena/api/recomendar/` →
adaptador del modelo + reglas → estrategia de la cadena → JSON con el
**slot de entrega** y un **folio** guardado en SQLite.

```
proyecto-congelados/
├── dataset-congelados/   generar_dataset.py, entrenar_arbol.py, pedidos_frios.csv
├── frescos/              este proyecto Django (app "cadena")
├── app_congelados/       app Flutter
└── docs/                 análisis de patrones, caso de corrección, comparación, capturas
```

## Entorno

Mismas versiones que el ejemplo de clase (`requirements.txt`) más
`django-cors-headers`. Desde `proyecto-congelados/`:

```bash
python -m venv .venv
source .venv/Scripts/activate        # Git Bash en Windows
# .\.venv\Scripts\Activate.ps1       # PowerShell
# source .venv/bin/activate          # Linux / macOS
pip install -r frescos/requirements.txt
```

## Base de datos y servidor

```bash
cd frescos
python manage.py migrate
python manage.py loaddata productos      # 20 productos del súper
python manage.py createsuperuser         # para entrar a /admin/
python manage.py runserver 0.0.0.0:8000
```

- Formulario: http://127.0.0.1:8000/cadena/
- Admin (productos y pedidos): http://127.0.0.1:8000/admin/

`0.0.0.0` hace que el servidor escuche en todas las interfaces, para que el
emulador o un celular en la misma red puedan llegar. `ALLOWED_HOSTS = ["*"]` y
`CORS_ALLOW_ALL_ORIGINS = True` están activados solo para desarrollo.

## API

| Método | Ruta | Qué hace |
|--------|------|----------|
| GET | `/cadena/` | Formulario HTML para probar el modelo |
| GET | `/cadena/api/productos/?q=&categoria=` | Catálogo con búsqueda por nombre/descripción y filtro por categoría |
| GET | `/cadena/api/productos/<id>/` | Detalle (404 en JSON si no existe) |
| POST | `/cadena/api/recomendar/` | Modelo + reglas + plan; guarda un `Pedido` y responde **201** |
| GET | `/cadena/api/pedidos/<folio>/` | Consulta un pedido por folio (acepta minúsculas) |
| POST | `/cadena/api/asistente/` | Chat del comprador: `{"mensaje": "..."}` → `intencion`, `respuesta`, `accion`… (Proyecto 2, ver `../docs/asistente.md`) |

Probar con el ejemplo:

```bash
curl -X POST http://127.0.0.1:8000/cadena/api/recomendar/ \
     -H "Content-Type: application/json" --data-binary @pedido.json
```

### Entrada

Los 12 campos de `pedido.json`:

- Numéricos: `distancia_km`, `peso_kg`, `volumen_l`, `temp_requerida_c`
  (-25 a 8), `temperatura_ambiente_c` (10 a 40), `num_articulos`, `valor_mxn`,
  `hora_salida` (7 a 22), `contiene_helado` (0/1).
- Texto: `categoria` (helado, carnes, mariscos, lacteos, verduras_congeladas,
  comida_preparada), `zona_destino` (centro, periferia, rural),
  `trafico` (bajo, medio, alto).

Opcionales:

- `"modelo": "arbol"` (único modelo disponible).
- `"productos": [{"id": 1, "cantidad": 2}, ...]` — el servidor calcula desde el
  catálogo `peso_kg`, `volumen_l`, `num_articulos`, `valor_mxn`, la
  `temp_requerida_c` más baja, `contiene_helado` y la `categoria` dominante (la
  del producto más frío). **Los campos enviados explícitamente tienen prioridad.**
  Es lo que usa la app Flutter.
- `"direccion": "Calle 123, Colonia, Ciudad"`: el servidor calcula
  (`cadena/ubicacion.py`):
  - `distancia_km`: ruta por calle desde la tienda (OSRM), o línea recta × 1.3
    si el servicio no responde.
  - `temperatura_ambiente_c`: pronóstico de **hoy** en el destino a la hora
    de salida (Open-Meteo); 30 °C si el clima no responde.
  - `hora_salida`: la hora actual.
  - `zona_destino`: ≤ 8 km centro, ≤ 25 km periferia, más es rural.

  El origen es `TIENDA_UBICACION` en `frescos/settings.py`. **Cámbialo por tu
  ubicación**, ahí o con las variables de entorno `TIENDA_LAT`, `TIENDA_LON` y
  `TIENDA_NOMBRE`. La dirección se ubica con Nominatim (OpenStreetMap), que
  necesita internet; lo calculado se guarda en `plan.destino`. La app Flutter
  manda el carrito, la dirección y el tráfico.
  - `400` si no se encuentra la dirección.
  - `503` si el mapa no responde.

Errores: `400` si el cuerpo no es JSON, faltan campos (`"campos": [...]`), un
numérico no es número, un texto no es válido, el modelo es desconocido o un
producto no existe; `503` si falta el `.joblib`; `404` para producto o folio
inexistente. Todos con `{"error": "..."}`.

### Qué trae la respuesta

- `folio` — 8 caracteres hexadecimales en mayúsculas (`uuid4`), p. ej. `3FA9C21B`
- `cadena`, `motivo`, `confianza` — cadena final y probabilidad que le dio el modelo
- `preferido_por_modelo`, `corregido_por_reglas` — si las reglas cambiaron la decisión
- `ranking` — probabilidades del modelo para las 4 cadenas
- `descartados` — cadenas que las reglas invalidaron, **con la razón concreta**
- `proceso` — pasos 1 a 6 (vista → modelo → ranking → reglas → cadena → estrategia)
- `plan` — lo arma la estrategia (`crear_cadena(...).planear(...)`):
  `minutos`, `empaque`, `margen_autonomia_min`, `costo_extra_mxn`, `indicacion` y
  `slot`:
  ```json
  "slot": {"dia": "hoy", "dia_siguiente": false,
           "hora_inicio": 14, "hora_fin": 16, "inicio": "14:00", "fin": "16:00",
           "texto": "Hoy de 14:00 a 16:00"}
  ```
  - Ventana de 2 h a partir de `hora_salida` + minutos de traslado redondeados a la hora.
  - Si termina después de las 21 h pasa a mañana de 9 a 12 (`dia_siguiente: true`).
- `entradas`, `productos`, `creado` — lo que se guardó en el `Pedido`

## Reglas de negocio (`cadena/reglas.py`)

| Cadena | Autonomía | Peso máx. | Volumen máx. |
|--------|-----------|-----------|--------------|
| `bolsa_termica` | 30 min | 8 kg | 25 L |
| `hielera_gel` | 90 min | 20 kg | 60 L |
| `hielo_seco` | 240 min | 15 kg | 45 L |
| `camion_refrigerado` | 1440 min | 1500 kg | 5000 L |

`minutos_traslado = distancia_km / velocidad(trafico) * 60` con bajo=35,
medio=25, alto=15 km/h. Una cadena es imposible si: traslado + 15 min de
margen > autonomía, o rebasa peso o volumen; si el producto va a ≤ -15 °C y es
bolsa térmica; si lleva helado con más de 28 °C de ambiente y no es hielo seco
ni camión; si es hielo seco y el producto va arriba de 0 °C; o si es zona rural
con más de 120 min y no es camión. Si todas se descartan se usa
`camion_refrigerado`.

## Modelo

| id | Archivo | Qué es |
|----|---------|--------|
| `arbol` | `cadena/modelo/modelo_cadena.joblib` | Árbol de decisión (~24 KB), 12 variables, accuracy ≈ 0.65 |

Regenerar el dataset y reentrenar (desde `proyecto-congelados/dataset-congelados/`):

```bash
python generar_dataset.py
python entrenar_arbol.py --salida ../frescos/cadena/modelo/modelo_cadena.joblib
```

Después de reentrenar hay que reiniciar `runserver` (el modelo se carga una
sola vez gracias a `@lru_cache`).

## Pruebas

```bash
python manage.py test cadena
```

23 pruebas: cada regla de `es_posible`/`razon_imposible`, el slot de entrega
(ventana de 2 h y paso al día siguiente), las 4 estrategias,
los endpoints de catálogo, el POST (incluido un caso real corregido por
reglas y el cálculo desde el carrito), la consulta por folio y los errores 400.

## App Flutter (`../app_congelados`)

Paquetes: `http`, `provider` y `shared_preferences`. El estado global (URL
del servidor y carrito) va con **Provider**; la carga y los errores de cada
pantalla, con `setState`/`FutureBuilder`.

```bash
cd ../app_congelados
flutter pub get
flutter analyze
flutter test
flutter run
```

La URL del backend se cambia en la app: ícono ⚙ → *Ajustes* (se guarda con
`shared_preferences`; el valor por defecto está en `lib/config.dart`).

| Dónde corre la app | URL en Ajustes |
|--------------------|----------------|
| Emulador de Android | `http://10.0.2.2:8000` (por defecto: es el `localhost` de la PC visto desde el emulador) |
| Celular físico (misma Wi-Fi) | `http://<IP de la PC>:8000`; la IP sale con `ipconfig` (Windows) o `ip a` (Linux). Si no conecta, permitir Python en el firewall de Windows. |
| Chrome (`flutter run -d chrome`) | `http://127.0.0.1:8000` |

En los tres casos Django debe correr con `runserver 0.0.0.0:8000`. El
`AndroidManifest.xml` ya trae el permiso `INTERNET` y
`android:usesCleartextTraffic="true"` porque el servidor de desarrollo es HTTP.
Para compilar la versión de escritorio de Windows hay que activar el *Modo de
desarrollador* de Windows (lo pide `flutter pub get` para los plugins).

Más detalle en `../docs/`: `analisis_patrones.md`, `caso_correccion.md`,
`comparacion.md` y `capturas.md`.
