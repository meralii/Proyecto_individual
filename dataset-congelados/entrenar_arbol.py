"""Entrena el árbol de decisión que sugiere la cadena de frío.

Mismo Pipeline que el ejemplo de clase:
    preparacion (ColumnTransformer: numéricas passthrough + OneHotEncoder)
    arbol (DecisionTreeClassifier max_depth=8, min_samples_leaf=5, random_state=42)

Uso:
    python entrenar_arbol.py
    python entrenar_arbol.py --salida ../frescos/cadena/modelo/modelo_cadena.joblib
"""
import argparse
import sys
from pathlib import Path

import joblib
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.metrics import classification_report
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder
from sklearn.tree import DecisionTreeClassifier

CARPETA = Path(__file__).resolve().parent

CAMPOS_NUMERICOS = [
    "distancia_km", "peso_kg", "volumen_l", "temp_requerida_c",
    "temperatura_ambiente_c", "num_articulos", "valor_mxn", "hora_salida",
    "contiene_helado",
]
CAMPOS_TEXTO = ["categoria", "zona_destino", "trafico"]
OBJETIVO = "cadena_frio"


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser()
    parser.add_argument("--datos", default=str(CARPETA / "pedidos_frios.csv"))
    parser.add_argument(
        "--salida",
        default=str(
            CARPETA.parent / "frescos" / "cadena" / "modelo" / "modelo_cadena.joblib"
        ),
    )
    args = parser.parse_args()

    df = pd.read_csv(args.datos)
    X = df[CAMPOS_NUMERICOS + CAMPOS_TEXTO]
    y = df[OBJETIVO]

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, stratify=y, random_state=42
    )

    modelo = Pipeline([
        ("preparacion", ColumnTransformer([
            ("numericas", "passthrough", CAMPOS_NUMERICOS),
            ("categoricas", OneHotEncoder(handle_unknown="ignore"), CAMPOS_TEXTO),
        ])),
        # random_state fijo (lo único que cambia respecto al de clase): sin él,
        # los empates entre splits pueden cambiar en cada entrenamiento y los
        # casos de docs/caso_correccion.md dejarían de reproducirse.
        ("arbol", DecisionTreeClassifier(
            max_depth=8, min_samples_leaf=5, random_state=42,
        )),
    ])
    modelo.fit(X_train, y_train)

    print(classification_report(y_test, modelo.predict(X_test)))

    salida = Path(args.salida)
    salida.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(modelo, salida)
    print(f"Modelo guardado en {salida} ({salida.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
