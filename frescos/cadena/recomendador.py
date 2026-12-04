from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from functools import lru_cache
from pathlib import Path

import joblib
import pandas as pd

from .reglas import razon_imposible

CARPETA_MODELOS = Path(__file__).resolve().parent / "modelo"

# Cadena que se usa si las reglas descartan todo lo que sugirió el modelo.
CADENA_FALLBACK = "camion_refrigerado"

MODELOS = {
    "arbol": {
        "archivo": "modelo_cadena.joblib",
        "nombre": "Árbol de decisión",
        "etiqueta_motivo": "árbol de decisión",
    },
}

CAMPOS_NUMERICOS = [
    "distancia_km", "peso_kg", "volumen_l", "temp_requerida_c",
    "temperatura_ambiente_c", "num_articulos", "valor_mxn", "hora_salida",
    "contiene_helado",
]
CAMPOS_TEXTO = ["categoria", "zona_destino", "trafico"]
CAMPOS = CAMPOS_NUMERICOS + CAMPOS_TEXTO


@dataclass(frozen=True)
class Sugerencia:
    cadena: str
    motivo: str


@dataclass
class ResultadoRecomendacion:
    cadena: str
    motivo: str
    modelo: str
    modelo_nombre: str
    preferido_por_modelo: str
    confianza: float
    corregido_por_reglas: bool
    ranking: list
    descartados: list
    proceso: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


class RecomendadorIA(ABC):
    @abstractmethod
    def sugerir(self, pedido: dict) -> Sugerencia:
        pass

    @abstractmethod
    def explicar(self, pedido: dict) -> ResultadoRecomendacion:
        pass


class RecomendadorSklearn(RecomendadorIA):
    """Cualquier Pipeline de scikit-learn con predict_proba → Sugerencia + proceso."""

    def __init__(self, clave: str):
        if clave not in MODELOS:
            raise ValueError(f"modelo desconocido: {clave}")
        info = MODELOS[clave]
        ruta = CARPETA_MODELOS / info["archivo"]
        if not ruta.exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Entrene el modelo y cópielo a cadena/modelo/."
            )
        self.clave = clave
        self.nombre = info["nombre"]
        self.etiqueta_motivo = info["etiqueta_motivo"]
        self._modelo = joblib.load(ruta)

    def sugerir(self, pedido):
        resultado = self.explicar(pedido)
        return Sugerencia(resultado.cadena, resultado.motivo)

    def explicar(self, pedido):
        proceso = [
            {
                "paso": 1,
                "titulo": "Pedido recibido",
                "detalle": (
                    "La vista valida los 12 campos (o los calcula desde el "
                    "carrito) y se los pasa al adaptador."
                ),
            },
            {
                "paso": 2,
                "titulo": f"El modelo ({self.nombre}) calcula probabilidades",
                "detalle": (
                    "predict_proba responde un porcentaje por cada cadena de "
                    "frío. Todavía no se elige nada definitivo."
                ),
            },
        ]

        datos = pd.DataFrame([pedido], columns=CAMPOS)
        probabilidades = self._modelo.predict_proba(datos)[0]
        ranking = sorted(
            [
                {"cadena": cadena, "confianza": round(float(p), 3)}
                for cadena, p in zip(self._modelo.classes_, probabilidades)
            ],
            key=lambda item: -item["confianza"],
        )
        preferido = ranking[0]["cadena"]

        proceso.append({
            "paso": 3,
            "titulo": "Ranking del modelo",
            "detalle": (
                f"Prefiere {preferido} "
                f"({ranking[0]['confianza']:.0%}). "
                "Las demás quedan como alternativas."
            ),
            "ranking": ranking,
        })

        descartados = []
        elegido = None
        confianza_elegida = 0.0
        for item in ranking:
            cadena = item["cadena"]
            razon = razon_imposible(cadena, pedido)
            if razon is None:
                elegido = cadena
                confianza_elegida = item["confianza"]
                break
            descartados.append({
                "cadena": cadena,
                "confianza": item["confianza"],
                "razon": razon,
            })

        proceso.append({
            "paso": 4,
            "titulo": "Las reglas filtran lo imposible",
            "detalle": (
                "Se recorre el ranking de más a menos probable y se descarta "
                "cualquier cadena que rompa la autonomía, el peso, el volumen "
                "o la temperatura del producto (ni calentarlo ni congelarlo)."
            ),
            "descartados": descartados,
        })

        if elegido is None:
            elegido = CADENA_FALLBACK
            confianza_elegida = next(
                i["confianza"] for i in ranking if i["cadena"] == CADENA_FALLBACK
            )
            motivo = "ninguna cadena sugerida era posible; se usa camión refrigerado"
            corregido = True
        else:
            motivo = f"{self.etiqueta_motivo}, confianza {confianza_elegida:.0%}"
            corregido = elegido != preferido
            if corregido:
                motivo += (
                    f"; se descartó {preferido} porque {descartados[0]['razon']}"
                )

        proceso.append({
            "paso": 5,
            "titulo": "Cadena de frío sugerida",
            "detalle": motivo,
            "cadena": elegido,
            "corregido_por_reglas": corregido,
        })

        proceso.append({
            "paso": 6,
            "titulo": "La estrategia de la cadena arma el plan",
            "detalle": (
                f'crear_cadena("{elegido}").planear(pedido) calcula minutos, '
                "empaque, costo extra y el slot de entrega. La vista solo "
                "ensambla la respuesta JSON y guarda el pedido."
            ),
        })

        return ResultadoRecomendacion(
            cadena=elegido,
            motivo=motivo,
            modelo=self.clave,
            modelo_nombre=self.nombre,
            preferido_por_modelo=preferido,
            confianza=confianza_elegida,
            corregido_por_reglas=corregido,
            ranking=ranking,
            descartados=descartados,
            proceso=proceso,
        )


def modelos_disponibles():
    disponibles = []
    for clave, info in MODELOS.items():
        ruta = CARPETA_MODELOS / info["archivo"]
        disponibles.append({
            "id": clave,
            "nombre": info["nombre"],
            "archivo": info["archivo"],
            "listo": ruta.exists(),
        })
    return disponibles


@lru_cache(maxsize=8)
def obtener_recomendador(clave: str = "arbol") -> RecomendadorIA:
    return RecomendadorSklearn(clave or "arbol")
