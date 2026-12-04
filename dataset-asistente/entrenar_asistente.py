"""Entrena el asistente del comprador (Proyecto 2). Enfoque HÍBRIDO:

1. Clasificador de intenciones (scikit-learn):
       texto → intención (saludo, rastreo_folio, por_que_cadena, …)
   Pipeline: FeatureUnion(TF-IDF de palabras 1-2 + TF-IDF de caracteres 2-4)
             + LogisticRegression.
   Los n-gramas de caracteres hacen que aguante faltas de ortografía
   («porq», «elado», «camion»).
2. Índice de recuperación del corpus (corpus/*.md):
   cada sección «## » es un chunk; se vectoriza con TF-IDF para que la duda
   del comprador recupere el párrafo más parecido (RAG extractivo: se cita
   el texto del negocio, no se genera).

Igual que entrenar_arbol.py: se entrena FUERA de Django, se imprime una
métrica y se guardan los artefactos. La vista solo los carga.

Uso:
    python generar_preguntas.py
    python entrenar_asistente.py
    python entrenar_asistente.py --salida ../frescos/cadena/modelo
"""
import argparse
import re
import sys
import unicodedata
from pathlib import Path

import joblib
import pandas as pd
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report, confusion_matrix
from sklearn.model_selection import cross_val_score, train_test_split
from sklearn.pipeline import FeatureUnion, Pipeline

CARPETA = Path(__file__).resolve().parent
SALIDA_DEFAULT = CARPETA.parent / "frescos" / "cadena" / "modelo"

# Mismo formato de folio que cadena/models.py (8 hexadecimales, al menos un
# dígito para no confundirlo con palabras). Se reemplaza por la palabra
# "folio" antes de entrenar y de predecir: así el modelo aprende «hay un
# folio», no los folios concretos. La MISMA función está en cadena/asistente.py.
FOLIO = re.compile(r"\b(?=[0-9a-fA-F]*\d)[0-9a-fA-F]{8}\b")


def normalizar(texto):
    return FOLIO.sub(" folio ", str(texto or "")).strip()


def crear_clasificador():
    caracteristicas = FeatureUnion([
        (
            "palabras",
            TfidfVectorizer(
                strip_accents="unicode", lowercase=True,
                ngram_range=(1, 2), sublinear_tf=True,
            ),
        ),
        (
            "caracteres",
            TfidfVectorizer(
                strip_accents="unicode", lowercase=True,
                analyzer="char_wb", ngram_range=(2, 4), sublinear_tf=True,
            ),
        ),
    ])
    return Pipeline([
        ("caracteristicas", caracteristicas),
        (
            "clasificador",
            LogisticRegression(
                max_iter=3000, C=8, class_weight="balanced", random_state=42,
            ),
        ),
    ])


def leer_corpus(carpeta):
    """Parte cada .md del corpus por secciones «## » (un chunk por sección)."""
    chunks = []
    for archivo in sorted(carpeta.glob("*.md")):
        if archivo.name.upper().startswith("LEEME"):
            continue
        titulo = archivo.stem
        seccion = None
        lineas = []

        def cerrar():
            texto = " ".join(" ".join(lineas).split())
            if seccion and texto:
                chunks.append({
                    "documento": archivo.name,
                    "titulo": titulo,
                    "seccion": seccion,
                    "texto": texto,
                })

        for linea in archivo.read_text(encoding="utf-8").splitlines():
            if linea.startswith("# "):
                titulo = linea[2:].strip()
            elif linea.startswith("## "):
                cerrar()
                seccion = linea[3:].strip()
                lineas = []
            elif seccion and not linea.startswith("Fuente:"):
                lineas.append(linea.strip())
        cerrar()
    return chunks


# Palabras que no dicen de qué trata la pregunta. Sin quitarlas, «¿qué le
# puedo comprar a mi hijo?» se parecía a cualquier chunk que dijera «puedes»
# o «mi pedido». Van sin acentos porque el vectorizador los quita antes.
PALABRAS_VACIAS = [
    "a", "al", "algo", "como", "con", "cual", "cuando", "de", "del", "donde",
    "el", "ella", "en", "es", "esta", "este", "esto", "hay", "la", "las", "le",
    "les", "lo", "los", "me", "mi", "mis", "muy", "no", "o", "para", "pero",
    "por", "porque", "puedo", "puede", "puedes", "que", "se", "si", "sin", "su",
    "sus", "te", "tu", "tus", "un", "una", "unos", "y", "ya", "yo", "quiero",
    "hola", "oye", "favor", "porfa", "tengo", "tiene", "tienen", "son", "ser",
]


# Cada palabra se corta a sus primeras letras (stemming por truncamiento):
# «hora» y «horario» → «hora», «entregan» y «entrega» → «entr». Sin esto,
# «¿a qué hora entregan?» no encontraba la sección «Horario de reparto».
LETRAS_RAIZ = 4


def raices(texto, vacias=PALABRAS_VACIAS, letras=LETRAS_RAIZ):
    """Texto → raíces sin acentos ni palabras vacías. La MISMA función está
    en cadena/asistente.py (BuscadorCorpus) para procesar la pregunta."""
    texto = unicodedata.normalize("NFD", str(texto or "").lower())
    texto = "".join(c for c in texto if unicodedata.category(c) != "Mn")
    palabras = re.findall(r"[a-z0-9]+", texto)
    return " ".join(p[:letras] for p in palabras if p not in vacias)


def crear_indice(chunks):
    vectorizador = TfidfVectorizer(ngram_range=(1, 2), sublinear_tf=True)
    # El título de la sección pesa doble: resume de qué trata el chunk.
    textos = [
        raices(f"{c['seccion']} {c['seccion']} {c['titulo']} {c['texto']}")
        for c in chunks
    ]
    matriz = vectorizador.fit_transform(textos)
    # Las palabras vacías y el largo de raíz viajan dentro del índice para que
    # el asistente procese la pregunta exactamente igual.
    return {
        "vectorizador": vectorizador,
        "matriz": matriz,
        "chunks": chunks,
        "vacias": list(PALABRAS_VACIAS),
        "letras_raiz": LETRAS_RAIZ,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--csv", default=str(CARPETA / "preguntas_comprador.csv"))
    parser.add_argument("--corpus", default=str(CARPETA / "corpus"))
    parser.add_argument("--salida", default=str(SALIDA_DEFAULT))
    args = parser.parse_args()

    ruta_csv = Path(args.csv)
    if not ruta_csv.exists():
        sys.exit(f"No existe {ruta_csv}. Corre primero: python generar_preguntas.py")

    datos = pd.read_csv(ruta_csv)
    textos = datos["texto"].map(normalizar)
    etiquetas = datos["intencion"]
    print(f"Dataset: {len(datos)} preguntas, {etiquetas.nunique()} intenciones")

    # ---------------------------------------------- 1. clasificador
    X_train, X_test, y_train, y_test = train_test_split(
        textos, etiquetas, test_size=0.25, random_state=42, stratify=etiquetas,
    )
    modelo = crear_clasificador()
    modelo.fit(X_train, y_train)
    predicho = modelo.predict(X_test)

    reporte = classification_report(y_test, predicho, zero_division=0)
    exactitud = (predicho == y_test).mean()
    validacion = cross_val_score(crear_clasificador(), textos, etiquetas, cv=5)
    clases = list(modelo.classes_)
    matriz = pd.DataFrame(
        confusion_matrix(y_test, predicho, labels=clases),
        index=clases, columns=clases,
    )

    texto_metricas = "\n".join([
        f"Exactitud (25 % de prueba, {len(y_test)} preguntas): {exactitud:.3f}",
        f"Validación cruzada 5 pliegues: {validacion.mean():.3f} ± {validacion.std():.3f}",
        "",
        reporte,
        "Matriz de confusión (filas = real, columnas = predicho):",
        matriz.to_string(),
    ])
    print(texto_metricas)

    # El artefacto final se entrena con TODAS las preguntas.
    modelo_final = crear_clasificador().fit(textos, etiquetas)

    # ---------------------------------------------- 2. índice del corpus
    chunks = leer_corpus(Path(args.corpus))
    indice = crear_indice(chunks)
    print(f"\nCorpus: {len(chunks)} chunks de {len({c['documento'] for c in chunks})} documentos")

    # ---------------------------------------------- guardar
    salida = Path(args.salida)
    salida.mkdir(parents=True, exist_ok=True)
    joblib.dump(modelo_final, salida / "modelo_asistente.joblib")
    joblib.dump(indice, salida / "corpus_asistente.joblib")
    (CARPETA / "metricas_asistente.txt").write_text(texto_metricas + "\n", encoding="utf-8")

    print(f"\nGuardado {salida / 'modelo_asistente.joblib'}")
    print(f"Guardado {salida / 'corpus_asistente.joblib'}")
    print(f"Métricas en {CARPETA / 'metricas_asistente.txt'}")

    print("\nEjemplos:")
    for frase in [
        "hola", "donde esta mi pedido 3FA9C21B", "por que me salio hielo seco",
        "tienen helado?", "a que hora entregan", "receta de tacos",
    ]:
        print(f"  {frase!r:40s} → {modelo_final.predict([normalizar(frase)])[0]}")


if __name__ == "__main__":
    main()
