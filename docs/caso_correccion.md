# Casos reales: las reglas corrigen al modelo

Los tres casos se ejecutaron contra el backend (`POST /cadena/api/recomendar/`)
con el árbol entrenado en `frescos/cadena/modelo/modelo_cadena.joblib`
(dataset con `seed 42` y árbol con `random_state=42`: reentrenar produce el
mismo modelo). El modelo recibe **12 campos**: ya no usa `prioridad` ni
`cliente_disponible_min`. Las entradas y las respuestas completas están en
[`docs/casos/`](casos/).

Para reproducirlos (desde `proyecto-congelados/`):

```bash
curl -X POST http://127.0.0.1:8000/cadena/api/recomendar/ \
     -H "Content-Type: application/json" \
     --data-binary @docs/casos/caso1_lacteos.json
```

> Los folios cambian en cada ejecución porque se generan con `uuid4`; las
> probabilidades, descartes, cadena final y slot son siempre los mismos.

## ¿Por qué el modelo se equivoca?

En `generar_dataset.py` la etiqueta sale de un puntaje con ruido `N(0, 0.6)` y
**no** consulta `reglas.py`. Por eso el dataset trae, por ejemplo, 150 pedidos
con producto arriba de 0 °C etiquetados `hielo_seco`. El árbol aprende "lo
usual" (pedido largo + calor → hielo seco) pero no sabe que el hielo seco a
-78 °C congela la leche. Esa restricción vive en `reglas.razon_imposible()` y
el recomendador la aplica recorriendo el ranking de más a menos probable.

---

## Caso 1 — Lácteos a 4 °C: el modelo quiere hielo seco

**Situación.** 4 kg de lácteos que deben ir a 4 °C, 28 km con tráfico alto
(28 / 15 × 60 = 112 min) y 30 °C de ambiente.

| Paso | Cadena | Prob. | Resultado de las reglas |
|------|--------|-------|-------------------------|
| 1 | `hielo_seco` | 87 % | ❌ el producto va a 4 °C y el hielo seco (-78 °C) lo congelaría |
| 2 | `hielera_gel` | 13 % | ❌ el traslado (112 min + 15 de margen) supera la autonomía de 90 min |
| 3 | `bolsa_termica` | 0 % | ❌ el traslado (112 min + 15 de margen) supera la autonomía de 30 min |
| 4 | `camion_refrigerado` | 0 % | ✅ es posible → **cadena final** |

**Explicación.** El árbol aprendió que un viaje de casi 2 h con calor suele
resolverse con hielo seco, pero la regla de temperatura "hacia abajo" lo
descarta: congelaría la leche. La hielera respetaría la temperatura, pero su
autonomía es de 90 min y el viaje necesita 112 + 15 de margen. La bolsa
tampoco alcanza. Queda el camión refrigerado, que el modelo tenía en 0 %: la
confianza final es 0 % precisamente porque la decisión la tomaron las reglas.
El plan del camión fija la caja a 4 °C (`temperatura_caja_c`), costo extra
$362. Slot: sale a las 10 h + 2 h de traslado (112 min redondeados) →
**Hoy de 12:00 a 14:00**.

Entrada (`casos/caso1_lacteos.json`):

```json
{
  "distancia_km": 28,
  "peso_kg": 4,
  "volumen_l": 4.2,
  "temp_requerida_c": 4,
  "temperatura_ambiente_c": 30,
  "num_articulos": 4,
  "valor_mxn": 480,
  "hora_salida": 10,
  "contiene_helado": 0,
  "categoria": "lacteos",
  "zona_destino": "periferia",
  "trafico": "alto"
}
```

Salida (sin `proceso` ni `entradas`; completa en `casos/caso1_lacteos_respuesta.json`):

```json
{
  "cadena": "camion_refrigerado",
  "motivo": "árbol de decisión, confianza 0%; se descartó hielo_seco porque el producto va a 4 °C y el hielo seco (-78 °C) lo congelaría",
  "preferido_por_modelo": "hielo_seco",
  "confianza": 0.0,
  "corregido_por_reglas": true,
  "ranking": [
    {"cadena": "hielo_seco", "confianza": 0.87},
    {"cadena": "hielera_gel", "confianza": 0.13},
    {"cadena": "bolsa_termica", "confianza": 0.0},
    {"cadena": "camion_refrigerado", "confianza": 0.0}
  ],
  "plan": {
    "cadena": "camion_refrigerado",
    "minutos": 112,
    "empaque": "caja de la unidad refrigerada (termoking) a la temperatura del producto",
    "margen_autonomia_min": 1313,
    "costo_extra_mxn": 362.0,
    "indicacion": "registrar la temperatura de la caja al salir y al entregar",
    "slot": {
      "dia": "hoy", "dia_siguiente": false,
      "hora_inicio": 12, "hora_fin": 14, "inicio": "12:00", "fin": "14:00",
      "texto": "Hoy de 12:00 a 14:00"
    },
    "temperatura_caja_c": 4.0
  }
}
```

---

## Caso 2 — Carne fresca a 3 °C: hielo seco → hielera con gel

**Situación.** 2.3 kg de carne refrigerada (no congelada) a 3 °C, 28.5 km con
tráfico medio (68 min), 37 °C de ambiente, sale a las 13 h.

**Qué pasó.** El modelo prefería `hielo_seco` (87 %). La regla lo descarta
porque el producto va a 3 °C y el hielo seco (-78 °C) lo congelaría. La
siguiente del ranking, `hielera_gel` (13 %), cumple todo: 68 + 15 = 83 min ≤ 90
de autonomía (margen 7 min), 2.3 kg ≤ 20 kg, 2.3 L ≤ 60 L y el producto no
está congelado. Es el caso "ideal" del patrón: las reglas solo bajan un lugar
en el ranking. Costo extra $38.45. Slot: 13 h + 1 h (68 min redondeados) →
**Hoy de 14:00 a 16:00**.

| Paso | Cadena | Prob. | Resultado de las reglas |
|------|--------|-------|-------------------------|
| 1 | `hielo_seco` | 87 % | ❌ el producto va a 3 °C y el hielo seco (-78 °C) lo congelaría |
| 2 | `hielera_gel` | 13 % | ✅ es posible → **cadena final** |

Entrada y salida completas: `casos/caso2_carne_fresca.json` y
`casos/caso2_carne_fresca_respuesta.json`.

---

## Caso 3 — Mariscos con helado a 31 °C: hielera con gel → camión

**Situación.** Carrito mixto: mariscos a 0 °C y un helado (`contiene_helado=1`),
7.9 kg, 10 km con tráfico medio (24 min) y **31 °C de ambiente**, sale a las 9 h.

| Paso | Cadena | Prob. | Resultado de las reglas |
|------|--------|-------|-------------------------|
| 1 | `hielera_gel` | 100 % | ❌ lleva helado con 31 °C de ambiente; solo hielo seco o camión lo mantienen sin derretirse |
| 2 | `bolsa_termica` | 0 % | ❌ el traslado (24 min + 15 de margen) supera la autonomía de 30 min |
| 3 | `camion_refrigerado` | 0 % | ✅ es posible → **cadena final** |

**Explicación.** El modelo estaba 100 % seguro de la hielera porque la
categoría dominante es mariscos y el viaje es corto. La regla del helado la
descarta: con más de 28 °C de ambiente solo hielo seco o camión evitan que se
derrita. La bolsa térmica tampoco aguanta 24 + 15 min. Entre las cadenas que
el modelo dejó en 0 %, el ranking conserva el orden alfabético de las clases
(`bolsa_termica`, `camion_refrigerado`, `hielo_seco`), así que la primera
posible es el **camión refrigerado** (caja a 0 °C, costo extra $290). Slot:
9 h + 0 h (24 min redondeados) → **Hoy de 09:00 a 11:00**.

Este caso muestra la regla de temperatura "hacia arriba" (no calentar el
producto), mientras que los casos 1 y 2 muestran la regla "hacia abajo" (no
congelar lo que va refrigerado).

Entrada y salida completas: `casos/caso3_mariscos_helado.json` y
`casos/caso3_mariscos_helado_respuesta.json`.
