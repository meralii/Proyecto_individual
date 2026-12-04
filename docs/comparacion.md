# Comparación con el ejemplo de clase (plataforma-entregas)

Los dos proyectos siguen el mismo patrón: un árbol de decisión de 4 clases
(allá `bicicleta`, `moto`, `camioneta`, `dron`; aquí `bolsa_termica`,
`hielera_gel`, `hielo_seco`, `camion_refrigerado`) entrega probabilidades con
`predict_proba`, y las reglas de negocio recorren ese ranking descartando lo
imposible por límites físicos (allá peso, volumen y distancia; aquí peso,
volumen y **autonomía** en minutos, que sale de la distancia y del tráfico con
`minutos_traslado()` más 15 min de margen). La diferencia principal es que en
congelados hay restricciones de **temperatura del producto en las dos
direcciones**: no calentarlo (la bolsa térmica no sostiene congelado y el
helado con más de 28 °C de ambiente solo viaja en hielo seco o camión), pero
tampoco congelarlo (el hielo seco, a -78 °C, queda prohibido para lácteos o
carne fresca arriba de 0 °C). Por eso aquí el modelo se equivoca en ambos
sentidos y las reglas corrigen casos como "lácteos en hielo seco" que en el
ejemplo de clase no existían (allá `refrigerado=1` solo forzaba la camioneta).
Igual que la `camioneta` era el medio de respaldo cuando nada más era posible,
aquí el *fallback* es `camion_refrigerado`, que tiene los límites más amplios
(1 440 min, 1 500 kg, 5 000 L). Otra diferencia es que el modelo ahora
devuelve también la razón concreta de cada descarte (`razon_imposible()` en
lugar de un `False` genérico) y un campo `confianza`. Por último, el plan ya
no es solo "minutos e indicación": cada estrategia de `cadenas.py` agrega
empaque, margen de autonomía, costo extra y un **slot de entrega** calculado
como una ventana de 2 h a partir de la llegada (hora de salida + traslado),
con paso al día siguiente después de las 21 h, y cada recomendación se
guarda como `Pedido` con un folio consultable desde la app Flutter.
