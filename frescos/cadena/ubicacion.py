"""Datos de entrega calculados a partir de la DIRECCIÓN del cliente.

El comprador solo escribe su dirección; el servidor calcula los campos que
antes se capturaban a mano:

    distancia_km            ruta en carretera desde la tienda (OSRM) o, si
                            el servicio no responde, línea recta × 1.3
    temperatura_ambiente_c  pronóstico de HOY en el destino (Open-Meteo) a
                            la hora de salida
    hora_salida             hora actual en America/Mexico_City
    zona_destino            según la distancia (mismos rangos del dataset)

Servicios externos (gratuitos, sin clave):
    - Nominatim (OpenStreetMap): dirección → coordenadas.
    - OSRM (router.project-osrm.org): distancia en carretera.
    - Open-Meteo: temperatura por hora.

Cada servicio está detrás de un adaptador; si mañana se usa otro proveedor
(Google, Mapbox…) solo cambia esa clase. Se usa urllib de la biblioteca
estándar para no agregar dependencias al requirements.txt.
"""
import json
import math
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import asdict, dataclass
from functools import lru_cache

from django.conf import settings
from django.utils import timezone

TIEMPO_ESPERA_S = 8
# Nominatim pide identificar la aplicación en el User-Agent.
AGENTE = "frescos-cadena-frio/1.0 (proyecto escolar Django)"

# Factor para pasar de línea recta a distancia por calle cuando no hay ruta.
FACTOR_CALLE = 1.3
# Si no se puede obtener el clima, se asume un día caluroso: es el caso
# más exigente para la cadena de frío (mejor sobrar frío que faltar).
TEMPERATURA_RESPALDO_C = 30.0

# Rangos de zona según distancia. En generar_dataset.py el centro va de 1 a
# 12 km, la periferia de 6 a 30 y lo rural de 20 a 70; se toman cortes
# dentro de esas franjas.
LIMITE_CENTRO_KM = 8
LIMITE_PERIFERIA_KM = 25


class ErrorUbicacion(Exception):
    """La dirección no se encontró (error del usuario → 400)."""


class ServicioNoDisponible(Exception):
    """Un servicio externo no respondió (→ 503)."""


@dataclass(frozen=True)
class Punto:
    lat: float
    lon: float
    descripcion: str = ""


@dataclass
class DatosCalculados:
    """DTO con los 4 campos para el modelo y cómo se obtuvieron."""

    distancia_km: float
    temperatura_ambiente_c: float
    hora_salida: int
    zona_destino: str
    direccion: str
    direccion_encontrada: str
    lat: float
    lon: float
    origen: str
    metodo_distancia: str
    temperatura_estimada: bool

    def campos_modelo(self):
        return {
            "distancia_km": self.distancia_km,
            "temperatura_ambiente_c": self.temperatura_ambiente_c,
            "hora_salida": self.hora_salida,
            "zona_destino": self.zona_destino,
        }

    def a_dict(self):
        return asdict(self)


def _leer_json(url, parametros):
    peticion = urllib.request.Request(
        f"{url}?{urllib.parse.urlencode(parametros)}",
        headers={"User-Agent": AGENTE, "Accept-Language": "es"},
    )
    try:
        with urllib.request.urlopen(peticion, timeout=TIEMPO_ESPERA_S) as respuesta:
            return json.loads(respuesta.read().decode("utf-8"))
    except (urllib.error.URLError, TimeoutError, ValueError) as error:
        raise ServicioNoDisponible(str(error)) from error


# ------------------------------------------------------------ adaptadores

class GeocodificadorNominatim:
    URL = "https://nominatim.openstreetmap.org/search"

    def buscar(self, direccion: str) -> Punto:
        return _buscar_en_cache(direccion.strip().lower())


@lru_cache(maxsize=256)
def _buscar_en_cache(direccion: str) -> Punto:
    # La caché evita repetir la misma consulta (política de uso de Nominatim).
    resultados = _leer_json(
        GeocodificadorNominatim.URL,
        {"q": direccion, "format": "jsonv2", "limit": 1, "countrycodes": "mx"},
    )
    if not resultados:
        raise ErrorUbicacion(
            "No encontré esa dirección. Escribe calle, número, colonia y ciudad."
        )
    r = resultados[0]
    return Punto(float(r["lat"]), float(r["lon"]), r.get("display_name", ""))


class RuteadorOSRM:
    URL = "https://router.project-osrm.org/route/v1/driving"

    def distancia_km(self, origen: Punto, destino: Punto):
        """(km, método). Si OSRM falla se usa línea recta × FACTOR_CALLE."""
        try:
            datos = _leer_json(
                f"{self.URL}/{origen.lon},{origen.lat};{destino.lon},{destino.lat}",
                {"overview": "false"},
            )
            if datos.get("code") == "Ok" and datos.get("routes"):
                return round(datos["routes"][0]["distance"] / 1000, 2), "ruta_osrm"
        except ServicioNoDisponible:
            pass
        recta = distancia_recta_km(origen, destino)
        return round(recta * FACTOR_CALLE, 2), "linea_recta_x1.3"


class ClimaOpenMeteo:
    URL = "https://api.open-meteo.com/v1/forecast"

    def temperatura(self, punto: Punto, hora: int):
        """(°C a esa hora de HOY, estimada?)."""
        try:
            datos = _leer_json(
                self.URL,
                {
                    "latitude": punto.lat,
                    "longitude": punto.lon,
                    "hourly": "temperature_2m",
                    "timezone": "America/Mexico_City",
                    "forecast_days": 1,
                },
            )
            temperaturas = datos["hourly"]["temperature_2m"]
            return round(float(temperaturas[min(hora, len(temperaturas) - 1)]), 1), False
        except (ServicioNoDisponible, KeyError, IndexError, TypeError, ValueError):
            return TEMPERATURA_RESPALDO_C, True


# -------------------------------------------------------------- cálculos

def distancia_recta_km(a: Punto, b: Punto) -> float:
    """Fórmula de haversine (km sobre la superficie de la Tierra)."""
    radio = 6371.0
    lat1, lat2 = math.radians(a.lat), math.radians(b.lat)
    dlat = lat2 - lat1
    dlon = math.radians(b.lon - a.lon)
    h = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 2 * radio * math.asin(math.sqrt(h))


def zona_por_distancia(km: float) -> str:
    if km <= LIMITE_CENTRO_KM:
        return "centro"
    if km <= LIMITE_PERIFERIA_KM:
        return "periferia"
    return "rural"


def ubicacion_tienda() -> Punto:
    tienda = settings.TIENDA_UBICACION
    return Punto(float(tienda["lat"]), float(tienda["lon"]), tienda.get("nombre", ""))


def calcular_entrega(
    direccion: str,
    geocodificador=None,
    ruteador=None,
    clima=None,
) -> DatosCalculados:
    """Dirección del cliente → los 4 campos de entrega para el modelo.

    Los servicios se pueden inyectar (por ejemplo, falsos en pruebas).
    """
    direccion = (direccion or "").strip()
    if len(direccion) < 5:
        raise ErrorUbicacion("Escribe la dirección completa de entrega.")

    geocodificador = geocodificador or GeocodificadorNominatim()
    ruteador = ruteador or RuteadorOSRM()
    clima = clima or ClimaOpenMeteo()

    origen = ubicacion_tienda()
    destino = geocodificador.buscar(direccion)
    distancia, metodo = ruteador.distancia_km(origen, destino)
    # Se asume que la entrega es el MISMO día del pedido, saliendo ya.
    hora = timezone.localtime().hour
    temperatura, estimada = clima.temperatura(destino, hora)

    return DatosCalculados(
        distancia_km=max(distancia, 0.1),
        temperatura_ambiente_c=temperatura,
        hora_salida=hora,
        zona_destino=zona_por_distancia(distancia),
        direccion=direccion,
        direccion_encontrada=destino.descripcion,
        lat=destino.lat,
        lon=destino.lon,
        origen=origen.descripcion,
        metodo_distancia=metodo,
        temperatura_estimada=estimada,
    )
