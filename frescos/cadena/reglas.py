# Límites que ningún modelo puede saltarse. El modelo aprende de ejemplos y
# a veces se equivoca; estas reglas vienen del negocio (cadena de frío) y no
# se negocian. A diferencia del ejemplo de clase, aquí hay restricciones de
# temperatura en las dos direcciones: no calentar el producto, pero tampoco
# congelar lo que solo debe ir refrigerado.

# Velocidad promedio del repartidor según tráfico (km/h). Es la misma tabla
# que usa dataset-congelados/generar_dataset.py.
VELOCIDAD_KMH = {"bajo": 35, "medio": 25, "alto": 15}

# Minutos extra de margen por carga, descarga y espera en la puerta.
MARGEN_MIN = 15

LIMITES = {
    "bolsa_termica": {"autonomia_min": 30, "peso_kg": 8, "volumen_l": 25},
    "hielera_gel": {"autonomia_min": 90, "peso_kg": 20, "volumen_l": 60},
    "hielo_seco": {"autonomia_min": 240, "peso_kg": 15, "volumen_l": 45},
    "camion_refrigerado": {"autonomia_min": 1440, "peso_kg": 1500, "volumen_l": 5000},
}

# Temperaturas de referencia (°C)
CONGELADO_C = -15        # a esta temperatura o menos el producto va congelado
AMBIENTE_CALIDO_C = 28   # arriba de esto el helado se derrite rápido
RURAL_LARGO_MIN = 120    # traslado rural que ya requiere unidad refrigerada


def minutos_traslado(pedido):
    """Minutos de camino: distancia / velocidad(tráfico) * 60."""
    velocidad = VELOCIDAD_KMH.get(pedido["trafico"], VELOCIDAD_KMH["medio"])
    return pedido["distancia_km"] / velocidad * 60


def razon_imposible(cadena, pedido):
    """Devuelve None si la cadena sirve, o el texto con el motivo concreto."""
    limite = LIMITES[cadena]
    minutos = minutos_traslado(pedido)

    if minutos + MARGEN_MIN > limite["autonomia_min"]:
        return (
            f"el traslado ({minutos:.0f} min + {MARGEN_MIN} de margen) supera "
            f"la autonomía de {limite['autonomia_min']} min"
        )
    if pedido["peso_kg"] > limite["peso_kg"]:
        return (
            f"el peso ({pedido['peso_kg']:g} kg) supera el máximo de "
            f"{limite['peso_kg']} kg"
        )
    if pedido["volumen_l"] > limite["volumen_l"]:
        return (
            f"el volumen ({pedido['volumen_l']:g} L) supera el máximo de "
            f"{limite['volumen_l']} L"
        )
    if pedido["temp_requerida_c"] <= CONGELADO_C and cadena == "bolsa_termica":
        return (
            f"el producto va a {pedido['temp_requerida_c']:g} °C y la bolsa "
            "térmica no sostiene congelado"
        )
    if (
        pedido["contiene_helado"]
        and pedido["temperatura_ambiente_c"] > AMBIENTE_CALIDO_C
        and cadena not in ("hielo_seco", "camion_refrigerado")
    ):
        return (
            f"lleva helado con {pedido['temperatura_ambiente_c']:g} °C de ambiente; "
            "solo hielo seco o camión lo mantienen sin derretirse"
        )
    if cadena == "hielo_seco" and pedido["temp_requerida_c"] > 0:
        return (
            f"el producto va a {pedido['temp_requerida_c']:g} °C y el hielo seco "
            "(-78 °C) lo congelaría"
        )
    if (
        pedido["zona_destino"] == "rural"
        and minutos > RURAL_LARGO_MIN
        and cadena != "camion_refrigerado"
    ):
        return (
            f"zona rural con {minutos:.0f} min de traslado (más de "
            f"{RURAL_LARGO_MIN}); solo va en camión refrigerado"
        )
    return None


def es_posible(cadena, pedido):
    return razon_imposible(cadena, pedido) is None
