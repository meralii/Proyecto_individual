"""Genera pedidos_frios.csv: 3000 pedidos sintéticos de un súper de congelados.

La etiqueta `cadena_frio` sale de un puntaje con ruido. A propósito NO respeta
exactamente las reglas de negocio (frescos/cadena/reglas.py): puede salir
hielo_seco para lácteos o bolsa_termica para un viaje largo. Así el modelo
aprende "lo usual" y a veces se equivoca; las reglas lo corrigen en Django.

Uso:
    python generar_dataset.py
    python generar_dataset.py --filas 3000 --salida pedidos_frios.csv
"""
import argparse
import sys
from pathlib import Path

import numpy as np
import pandas as pd

CATEGORIAS = [
    "helado", "carnes", "mariscos", "lacteos",
    "verduras_congeladas", "comida_preparada",
]
PESO_CATEGORIAS = [0.22, 0.2, 0.13, 0.17, 0.13, 0.15]

ZONAS = ["centro", "periferia", "rural"]
PESO_ZONAS = [0.45, 0.35, 0.2]
TRAFICOS = ["bajo", "medio", "alto"]

# Misma fórmula que reglas.minutos_traslado
VELOCIDAD_KMH = {"bajo": 35, "medio": 25, "alto": 15}

# Precio aproximado por kg de cada categoría (MXN)
PRECIO_KG = {
    "helado": 180, "carnes": 220, "mariscos": 320,
    "lacteos": 90, "verduras_congeladas": 70, "comida_preparada": 150,
}

# Umbrales del puntaje → clase.
# Los del enunciado (1.0 / 2.2 / 3.4) dejaban camion_refrigerado en 41 % y
# bolsa_termica en 11 %; con estos quedan 14 / 27 / 31 / 28 %.
UMBRALES = [
    (1.3, "bolsa_termica"),
    (2.6, "hielera_gel"),
    (4.1, "hielo_seco"),
]
CLASE_FINAL = "camion_refrigerado"


def temperatura_por_categoria(rng, categoria):
    """Temperatura requerida coherente con el tipo de producto (°C)."""
    if categoria == "helado":
        return rng.uniform(-25, -18)
    if categoria in ("carnes", "mariscos"):
        # 70 % congelado, 30 % refrigerado (fresco)
        if rng.random() < 0.7:
            return rng.uniform(-22, -15)
        return rng.uniform(0, 4)
    if categoria == "lacteos":
        return rng.uniform(2, 6)
    if categoria == "verduras_congeladas":
        return rng.uniform(-20, -15)
    # comida_preparada: mitad congelada, mitad refrigerada
    if rng.random() < 0.5:
        return rng.uniform(-20, -15)
    return rng.uniform(3, 8)


def generar(filas=3000, seed=42):
    rng = np.random.default_rng(seed)
    registros = []
    for _ in range(filas):
        categoria = rng.choice(CATEGORIAS, p=PESO_CATEGORIAS)
        zona = rng.choice(ZONAS, p=PESO_ZONAS)
        trafico = rng.choice(TRAFICOS, p=[0.3, 0.45, 0.25])

        if zona == "centro":
            distancia = rng.uniform(1, 12)
        elif zona == "periferia":
            distancia = rng.uniform(6, 30)
        else:
            distancia = rng.uniform(20, 70)

        # Pedidos de casa (la mayoría) y de negocio (pocos, pesados)
        if rng.random() < 0.88:
            peso = rng.lognormal(mean=1.3, sigma=0.65)
        else:
            peso = rng.uniform(25, 180)
        peso = float(np.clip(peso, 0.3, 400))
        volumen = peso * rng.uniform(1.6, 2.8)
        num_articulos = int(np.clip(round(peso / rng.uniform(0.5, 1.5)), 1, 200))
        valor = peso * PRECIO_KG[categoria] * rng.uniform(0.8, 1.25)

        temp_req = temperatura_por_categoria(rng, categoria)
        if categoria == "helado":
            contiene_helado = 1
        else:
            contiene_helado = int(rng.random() < 0.1)
        temp_amb = rng.uniform(10, 40)
        hora = int(rng.integers(7, 23))

        minutos = distancia / VELOCIDAD_KMH[trafico] * 60
        puntaje = (
            (temp_req <= -15) * 1.5
            + contiene_helado
            + (temp_amb > 28)
            + minutos / 60
            + peso / 20
            + (zona == "rural") * 0.5
            + rng.normal(0, 0.6)
        )
        cadena = CLASE_FINAL
        for limite, nombre in UMBRALES:
            if puntaje < limite:
                cadena = nombre
                break

        registros.append({
            "distancia_km": round(distancia, 2),
            "peso_kg": round(peso, 2),
            "volumen_l": round(volumen, 2),
            "temp_requerida_c": round(temp_req, 1),
            "temperatura_ambiente_c": round(temp_amb, 1),
            "num_articulos": num_articulos,
            "valor_mxn": round(valor, 2),
            "hora_salida": hora,
            "contiene_helado": contiene_helado,
            "categoria": categoria,
            "zona_destino": zona,
            "trafico": trafico,
            "cadena_frio": cadena,
        })
    return pd.DataFrame(registros)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser()
    parser.add_argument("--filas", type=int, default=3000)
    parser.add_argument(
        "--salida",
        default=str(Path(__file__).resolve().parent / "pedidos_frios.csv"),
    )
    args = parser.parse_args()

    df = generar(args.filas)
    df.to_csv(args.salida, index=False)
    print(f"Guardado {args.salida} ({len(df)} filas)")
    print()
    print("Distribución de cadena_frio:")
    print(df["cadena_frio"].value_counts())
    print()
    print(df["cadena_frio"].value_counts(normalize=True).round(3))

    # Ejemplos que rompen reglas a propósito (el modelo los aprenderá)
    lacteos_hielo = df[(df["temp_requerida_c"] > 0) & (df["cadena_frio"] == "hielo_seco")]
    print()
    print(f"Filas con producto > 0 °C etiquetado hielo_seco: {len(lacteos_hielo)}")


if __name__ == "__main__":
    main()
