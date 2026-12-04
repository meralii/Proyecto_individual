# Corpus del asistente (recuperación)

Documentos que el asistente puede **citar** al comprador. `entrenar_asistente.py`
los parte en trozos (chunks) y arma un índice TF-IDF que se guarda en
`corpus_asistente.joblib`.

- **Regla de chunking:** un chunk = una sección `## ` (una sola idea, 40–90
  palabras). El título del documento y de la sección viajan con el chunk para
  citarlo. Si una regla se partiera a la mitad, el asistente citaría media
  regla; por eso cada sección es corta y completa.
- **Criterios para aceptar un chunk:** dirigido al comprador, fecha de
  actualización, una sola idea, sin datos personales ni folios reales, y
  verificable contra el código (`cadena/reglas.py`, `cadena/cadenas.py`).

| Documento | Origen | Apto para el comprador |
|-----------|--------|------------------------|
| `horarios_entrega.md` | política de reparto (coincide con `calcular_slot`) | sí |
| `cadenas_de_frio.md` | manual de empaque (coincide con `LIMITES`) | sí |
| `costos_envio.md` | tarifas (coincide con `costo_extra` de cada estrategia) | sí |
| `devoluciones.md` | política de devoluciones | sí |
| `cuidados_al_recibir.md` | guía de conservación | sí |
| `pedidos_y_pagos.md` | preguntas frecuentes | sí |

**Fuera del índice a propósito:** el `.joblib` del recomendador, el CSV de
pedidos, la base SQLite y los pesos o probabilidades internos del modelo. Los
datos vivos (folio, pedido, productos) no se copian al corpus: el asistente
los consulta en la base en el momento.
