"""Estrategias de cadena de frío (equivalente a medios.py del ejemplo de clase).

Cada cadena sabe armar su propio plan: minutos, empaque, margen de autonomía,
costo extra, indicación y el SLOT DE ENTREGA que se le promete al cliente.
"""
from abc import ABC, abstractmethod

from .reglas import LIMITES, MARGEN_MIN, minutos_traslado

VENTANA_H = 2
HORA_CIERRE = 21
SLOT_DIA_SIGUIENTE = (9, 12)


def _hora(h):
    return f"{int(h):02d}:00"


def calcular_slot(pedido, minutos):
    """Ventana de entrega de 2 h que empieza cuando el repartidor ya pudo
    llegar: hora_salida + minutos de traslado, redondeado a la hora.

    Si la ventana termina después de las 21 h pasa al día siguiente de 9 a 12.
    """
    salida = int(pedido["hora_salida"])
    inicio = salida + int(minutos / 60 + 0.5)
    fin = inicio + VENTANA_H

    dia_siguiente = fin > HORA_CIERRE
    if dia_siguiente:
        inicio, fin = SLOT_DIA_SIGUIENTE

    dia = "mañana" if dia_siguiente else "hoy"
    return {
        "dia": dia,
        "dia_siguiente": dia_siguiente,
        "hora_inicio": inicio,
        "hora_fin": fin,
        "inicio": _hora(inicio),
        "fin": _hora(fin),
        "texto": f"{dia.capitalize()} de {_hora(inicio)} a {_hora(fin)}",
    }


class CadenaDeFrio(ABC):
    nombre = ""
    empaque = ""
    indicacion = ""

    @abstractmethod
    def costo_extra(self, pedido: dict, minutos: float) -> float:
        pass

    def planear(self, pedido: dict) -> dict:
        minutos = minutos_traslado(pedido)
        autonomia = LIMITES[self.nombre]["autonomia_min"]
        return {
            "cadena": self.nombre,
            "minutos": round(minutos),
            "empaque": self.empaque,
            "margen_autonomia_min": round(autonomia - minutos - MARGEN_MIN),
            "costo_extra_mxn": round(self.costo_extra(pedido, minutos), 2),
            "indicacion": self.indicacion,
            "slot": calcular_slot(pedido, minutos),
        }


class BolsaTermica(CadenaDeFrio):
    nombre = "bolsa_termica"
    empaque = "bolsa térmica aluminizada con cierre"
    indicacion = "entregar directo, sin paradas intermedias; no dejar al sol"

    def costo_extra(self, pedido, minutos):
        return 0


class HieleraGel(CadenaDeFrio):
    nombre = "hielera_gel"
    empaque = "hielera rígida con 4 geles refrigerantes"
    indicacion = "geles congelados al menos 12 h antes; cerrar bien la tapa"

    def costo_extra(self, pedido, minutos):
        return 35 + pedido["peso_kg"] * 1.5


class HieloSeco(CadenaDeFrio):
    nombre = "hielo_seco"
    empaque = "caja de poliestireno con hielo seco (≈1 kg por cada 3 kg)"
    indicacion = (
        "ventilar el compartimento y usar guantes; no cerrar herméticamente "
        "por el CO₂"
    )

    def costo_extra(self, pedido, minutos):
        return 90 + pedido["peso_kg"] / 3 * 45


class CamionRefrigerado(CadenaDeFrio):
    nombre = "camion_refrigerado"
    empaque = "caja de la unidad refrigerada (termoking) a la temperatura del producto"
    indicacion = "registrar la temperatura de la caja al salir y al entregar"

    def costo_extra(self, pedido, minutos):
        return 250 + pedido["distancia_km"] * 4

    def planear(self, pedido):
        plan = super().planear(pedido)
        plan["temperatura_caja_c"] = pedido["temp_requerida_c"]
        return plan


CADENAS = {
    "bolsa_termica": BolsaTermica,
    "hielera_gel": HieleraGel,
    "hielo_seco": HieloSeco,
    "camion_refrigerado": CamionRefrigerado,
}


def crear_cadena(nombre: str) -> CadenaDeFrio:
    return CADENAS[nombre]()
