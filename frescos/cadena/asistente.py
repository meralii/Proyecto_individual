"""Asistente del comprador (Proyecto 2).

Flujo: pregunta → modelo del asistente (intención) → datos del sistema
(pedido por folio, catálogo o corpus) → respuesta JSON.

- El modelo (`modelo/modelo_asistente.joblib`) SOLO clasifica la intención.
  Se entrena fuera de Django con dataset-asistente/entrenar_asistente.py.
- El corpus (`modelo/corpus_asistente.joblib`) es un índice TF-IDF de los
  documentos de la tienda; el asistente CITA el párrafo recuperado, no lo
  inventa.
- La cadena de frío NO la decide el asistente: la decide el recomendador
  (recomendador.py + reglas.py). El asistente lee la decisión ya guardada en
  el Pedido o manda al comprador al flujo de recomendar.

Patrones: Adapter (ClasificadorIntenciones, BuscadorCorpus), DTO
(Intencion, Fragmento, RespuestaAsistente), caché/singleton
(obtener_asistente) e inyección de dependencias (FuenteDatos la implementa
la vista con el ORM).
"""
import re
import unicodedata
from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from datetime import datetime
from functools import lru_cache
from pathlib import Path

import joblib
from django.utils import timezone

from .models import CADENAS, CATEGORIAS

CARPETA_MODELOS = Path(__file__).resolve().parent / "modelo"
ARCHIVO_MODELO = "modelo_asistente.joblib"
ARCHIVO_CORPUS = "corpus_asistente.joblib"

# Por debajo de esta probabilidad el asistente no se arriesga: responde como
# fuera de dominio en lugar de adivinar.
UMBRAL_CONFIANZA = 0.25
# Similitud mínima (coseno TF-IDF) para citar un chunk del corpus.
UMBRAL_CORPUS = 0.20

NOMBRE_CADENA = dict(CADENAS)
NOMBRE_CATEGORIA = dict(CATEGORIAS)

# Mismo patrón que dataset-asistente/entrenar_asistente.py: 8 hexadecimales
# con al menos un dígito (formato de generar_folio en models.py).
FOLIO = re.compile(r"\b(?=[0-9a-fA-F]*\d)[0-9a-fA-F]{8}\b")


def normalizar(texto):
    """Igual que en el entrenamiento: el folio concreto se vuelve «folio»."""
    return FOLIO.sub(" folio ", str(texto or "")).strip()


def sacar_folio(texto):
    m = FOLIO.search(texto or "")
    return m.group(0).upper() if m else None


def sin_acentos(texto):
    texto = unicodedata.normalize("NFD", str(texto or "").lower())
    return "".join(c for c in texto if unicodedata.category(c) != "Mn")


# ------------------------------------------------------------------ DTOs

@dataclass(frozen=True)
class Intencion:
    etiqueta: str
    confianza: float


@dataclass(frozen=True)
class Fragmento:
    documento: str
    titulo: str
    seccion: str
    texto: str
    similitud: float


@dataclass
class RespuestaAsistente:
    """Contrato con la UI: intencion y respuesta siempre vienen."""

    intencion: str
    confianza: float
    respuesta: str
    folio: str | None = None
    # Pantalla «normal» que la app puede abrir: consultar_folio, recomendar,
    # catalogo o None.
    accion: str | None = None
    pedido: dict | None = None
    productos: list = field(default_factory=list)
    fuentes: list = field(default_factory=list)
    sugerencias: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


# ------------------------------------------------------------- adaptadores

class ClasificadorIntenciones:
    """Adapter: Pipeline de scikit-learn → Intencion(etiqueta, confianza)."""

    def __init__(self, ruta: Path):
        if not ruta.exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Corre dataset-asistente/entrenar_asistente.py."
            )
        self._modelo = joblib.load(ruta)

    def clasificar(self, texto: str) -> Intencion:
        probabilidades = self._modelo.predict_proba([normalizar(texto)])[0]
        mejor = probabilidades.argmax()
        return Intencion(
            etiqueta=str(self._modelo.classes_[mejor]),
            confianza=round(float(probabilidades[mejor]), 3),
        )


class BuscadorCorpus:
    """Adapter: índice TF-IDF guardado → lista de Fragmento ordenada."""

    def __init__(self, ruta: Path):
        if not ruta.exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Corre dataset-asistente/entrenar_asistente.py."
            )
        indice = joblib.load(ruta)
        self._vectorizador = indice["vectorizador"]
        self._matriz = indice["matriz"]
        self._chunks = indice["chunks"]
        self._vacias = set(indice.get("vacias", []))
        self._letras = indice.get("letras_raiz", 0)

    def _raices(self, texto: str) -> str:
        """Igual que raices() en entrenar_asistente.py: sin acentos, sin
        palabras vacías y cada palabra cortada a sus primeras letras."""
        palabras = re.findall(r"[a-z0-9]+", sin_acentos(texto))
        if not self._letras:
            return " ".join(palabras)
        return " ".join(p[: self._letras] for p in palabras if p not in self._vacias)

    def buscar(self, texto: str, k: int = 2, minimo: float = UMBRAL_CORPUS):
        consulta = self._vectorizador.transform([self._raices(texto)])
        # Los vectores TF-IDF ya vienen normalizados (L2): el producto punto
        # es la similitud coseno.
        similitudes = (self._matriz @ consulta.T).toarray().ravel()
        orden = similitudes.argsort()[::-1][:k]
        return [
            Fragmento(**self._chunks[i], similitud=round(float(similitudes[i]), 3))
            for i in orden
            if similitudes[i] >= minimo
        ]

    def seccion(self, titulo: str):
        """Chunk cuya sección empieza con `titulo` (sin acentos), o None."""
        buscado = sin_acentos(titulo)
        for chunk in self._chunks:
            if sin_acentos(chunk["seccion"]).startswith(buscado):
                return Fragmento(**chunk, similitud=1.0)
        return None


class FuenteDatos(ABC):
    """Datos vivos del sistema. La implementa la vista con el ORM; así el
    asistente no depende de Django ni de SQLite."""

    @abstractmethod
    def buscar_pedido(self, folio: str) -> dict | None:
        """Pedido.a_dict() o None si no existe."""

    @abstractmethod
    def listar_productos(self) -> list:
        """Lista de Producto.a_dict()."""


# --------------------------------------------------------------- catálogo

PALABRAS_VACIAS = {
    "tienen", "tienes", "tiene", "venden", "vendes", "busco", "buscar", "quiero",
    "que", "hay", "de", "del", "el", "la", "los", "las", "un", "una", "unos",
    "algo", "para", "precio", "cuanto", "cuesta", "producto", "productos", "me",
    "mi", "muestrame", "catalogo", "stock", "con", "y", "o", "al", "en", "por",
    "favor", "porfa", "lo", "mas", "es", "son", "hola", "oye", "necesito",
    "congelado", "congelados", "refrigerado", "refrigerados", "barato",
    "barata", "baratos", "economico", "economica", "fiesta", "venta",
    "comprar", "compro", "compra", "llevo", "pedir", "recomiendas", "recomienda",
    "recomiendame", "sugieres", "sugiere", "ideas", "puedo", "rico", "hoy",
    "vendido", "gusta", "les", "le", "mis", "fin", "semana", "dame",
}

SINONIMOS_CATEGORIA = {
    "helado": ["helado", "nieve", "paleta", "postre", "sandwich", "dulce", "nino", "hijo"],
    "carnes": ["carne", "res", "pollo", "arrachera", "hamburguesa", "asar", "asador", "asada", "pechuga", "molida"],
    "mariscos": ["marisco", "camaron", "pescado", "salmon", "tilapia", "filete"],
    "lacteos": ["lacteo", "leche", "queso", "yogur", "mantequilla", "desayuno"],
    "verduras_congeladas": ["verdura", "papa", "brocoli", "vegetal", "mezcla", "saludable", "botanear", "botana"],
    "comida_preparada": ["comida", "lasana", "tamal", "preparada", "cena"],
}


def _raiz(palabra):
    """Singular aproximado: «helados» → «helado», «tamales» → «tamal»."""
    for sufijo in ("es", "s"):
        if len(palabra) > 4 and palabra.endswith(sufijo):
            return palabra[: -len(sufijo)]
    return palabra


# Frases que piden QUITAR algo: «soy alérgico a las verduras», «sin lactosa»,
# «no como carne ni pescado». Lo que sigue a la frase se excluye.
EXCLUSION = re.compile(
    r"\b(?:alergic[oa]s?|alergia|intolerantes?|sin|evito|evitar|excepto|menos|"
    r"nada de|no (?:como|comemos|come|comer|quiero|tolero|puedo comer|"
    r"me gustan?|le gustan?|les gustan?))\b([^,.;:!?]*)"
)
# Las palabras que disparan la exclusión no son lo que se busca («sin»
# coincidiría con «mantequilla sin sal»).
PALABRAS_EXCLUSION = {
    "alergico", "alergica", "alergicos", "alergicas", "alergia", "intolerante",
    "intolerantes", "sin", "evito", "evitar", "excepto", "menos", "nada", "como",
    "comemos", "come", "comer", "tolero", "gustan", "soy", "vegetariano",
    "vegetariana", "vegano", "vegana",
}
# Palabras de relleno dentro de lo excluido («a las», «ni», «y»).
RELLENO_EXCLUSION = {
    "a", "al", "la", "las", "el", "los", "lo", "de", "del", "con", "ni", "y",
    "o", "e", "comer", "nada", "soy", "es", "son", "nosotros", "mi", "hijo",
}
# Restricciones que tachan departamentos completos.
EXCLUSION_ESPECIAL = {
    "lactosa": {"lacteos", "helado"},
    "lacteo": {"lacteos", "helado"},
    "vegetarian": {"carnes", "mariscos"},
    "vegan": {"carnes", "mariscos", "lacteos", "helado"},
}


def _exclusiones(texto_n):
    """Palabras (en raíz) que el comprador NO quiere."""
    excluidas = []
    for m in EXCLUSION.finditer(texto_n):
        for palabra in re.findall(r"[a-zñ]+", m.group(1)):
            if palabra in RELLENO_EXCLUSION:
                continue
            if palabra in PALABRAS_VACIAS or palabra == "pero":
                break  # «…verduras, que me recomiendas» → ya terminó la lista
            excluidas.append(_raiz(palabra))
    for clave in ("vegetarian", "vegan"):
        if clave in texto_n:
            excluidas.append(clave)
    return excluidas


def filtrar_productos(texto, productos, limite=5):
    """Busca en el catálogo sin acentos ni plurales, respetando lo que el
    comprador pide excluir (alergias, «sin…», «no como…»).

    Devuelve (lista, encontrado, departamentos_excluidos).
    """
    texto_n = sin_acentos(texto)
    excluidas = _exclusiones(texto_n)
    categorias_excluidas = set()
    for palabra in excluidas:
        for clave, cats in EXCLUSION_ESPECIAL.items():
            if palabra.startswith(clave):
                categorias_excluidas |= cats
        for cat, sinonimos in SINONIMOS_CATEGORIA.items():
            if any(_raiz(s) == palabra for s in sinonimos):
                categorias_excluidas.add(cat)

    palabras = [
        _raiz(p) for p in re.findall(r"[a-zñ]+", texto_n)
        if p not in PALABRAS_VACIAS and p not in PALABRAS_EXCLUSION
        and len(p) >= 3 and _raiz(p) not in excluidas
    ]
    categorias = {
        cat for cat, sinonimos in SINONIMOS_CATEGORIA.items()
        if any(_raiz(s) in palabras for s in sinonimos)
    } - categorias_excluidas
    barato = any(p in texto_n for p in ("barat", "economic", "precio bajo"))

    def tokens_de(p):
        return re.findall(r"[a-zñ]+", sin_acentos(f"{p['nombre']} {p.get('descripcion', '')}"))

    # Primero se quita lo excluido: nunca se sugiere, aunque coincida.
    productos = [
        p for p in productos
        if p["categoria"] not in categorias_excluidas
        and not any(t.startswith(x) for x in excluidas for t in tokens_de(p))
    ]

    puntuados = []
    for p in productos:
        tokens = tokens_de(p)
        # Se compara por inicio de palabra: «res» no debe coincidir con «fresca».
        puntos = sum(2 for palabra in palabras if any(t.startswith(palabra) for t in tokens))
        if p["categoria"] in categorias:
            puntos += 1
        if puntos:
            puntuados.append((puntos, p))

    encontrado = bool(puntuados)
    if not encontrado and not barato:
        # Pide ideas sin decir qué («¿qué me recomiendas?»): uno de cada
        # departamento, con stock, en lugar de lo más barato.
        por_categoria = {}
        for p in sorted(productos, key=lambda p: -p.get("stock", 0)):
            por_categoria.setdefault(p["categoria"], p)
        lista = list(por_categoria.values())
    elif not encontrado or barato:
        candidatos = [p for _, p in puntuados] or list(productos)
        lista = sorted(candidatos, key=lambda p: p["precio_mxn"])
    else:
        lista = [p for _, p in sorted(puntuados, key=lambda x: (-x[0], x[1]["precio_mxn"]))]
    excluidos = [NOMBRE_CATEGORIA[c] for c in sorted(categorias_excluidas)]
    if not excluidos and excluidas:
        excluidos = excluidas
    return lista[:limite], encontrado, excluidos


# ------------------------------------------------------ cadenas mencionadas

# Palabras (sin acentos) con las que el comprador nombra cada cadena.
MENCIONES_CADENA = {
    "hielo_seco": ("hielo seco",),
    "camion_refrigerado": ("camion", "unidad refrigerada"),
    "hielera_gel": ("hielera", "gel"),
    "bolsa_termica": ("bolsa",),
}
PIDE_LISTA = re.compile(
    r"\b(cuales|cuantas|tipos?|opciones|lista|hay|existen|manejan|tienen|ofrecen)\b"
)
PIDE_COSTO = re.compile(r"\b(cuesta|cuestan|costo|cobran|precio|vale|pagar)\b")


def cadena_mencionada(texto):
    """Clave de la cadena que nombra el comprador («hielo seco» → hielo_seco)."""
    texto_n = sin_acentos(texto)
    for clave, palabras in MENCIONES_CADENA.items():
        if any(re.search(rf"\b{p}", texto_n) for p in palabras):
            return clave
    return None


# --------------------------------------------------------------- asistente

SUGERENCIAS_INICIO = [
    "¿Dónde está mi pedido?",
    "¿Por qué me salió hielo seco?",
    "¿Tienen helado?",
    "¿A qué hora entregan?",
]


def _num(valor):
    return f"{valor:g}" if isinstance(valor, (int, float)) else "?"


def _fecha(iso):
    try:
        # El pedido se guarda en UTC; se muestra en la hora de México (TIME_ZONE).
        return timezone.localtime(datetime.fromisoformat(iso)).strftime("%d/%m/%Y %H:%M")
    except (TypeError, ValueError):
        return iso or ""


def resumir_pedido(pedido):
    """Lo que la UI necesita para mostrar la tarjeta del pedido."""
    plan = pedido.get("plan") or {}
    return {
        "folio": pedido["folio"],
        "cadena": pedido["cadena"],
        "cadena_nombre": NOMBRE_CADENA.get(pedido["cadena"], pedido["cadena"]),
        "slot": (plan.get("slot") or {}).get("texto", ""),
        "empaque": plan.get("empaque", ""),
        "costo_extra_mxn": plan.get("costo_extra_mxn"),
        "corregido_por_reglas": pedido.get("corregido_por_reglas", False),
        "creado": pedido.get("creado"),
    }


class Asistente:
    """Elige qué hacer según la intención (tabla de manejadores)."""

    def __init__(self, clasificador: ClasificadorIntenciones, buscador: BuscadorCorpus):
        self.clasificador = clasificador
        self.buscador = buscador
        self._manejadores = {
            "saludo": self._saludo,
            "despedida": self._despedida,
            "rastreo_folio": self._rastreo_folio,
            "por_que_cadena": self._por_que_cadena,
            "pregunta_cadena": self._pregunta_cadena,
            "buscar_producto": self._buscar_producto,
            "duda_tienda": self._duda_tienda,
            "no_se": self._no_se,
        }

    def responder(self, texto: str, datos: FuenteDatos) -> RespuestaAsistente:
        texto = (texto or "").strip()
        if not texto:
            return RespuestaAsistente(
                intencion="no_se",
                confianza=0.0,
                respuesta="Escríbeme una pregunta sobre tu pedido, los productos o la entrega.",
                sugerencias=SUGERENCIAS_INICIO,
            )

        intencion = self.clasificador.clasificar(texto)
        folio = sacar_folio(texto)
        etiqueta = intencion.etiqueta
        if intencion.confianza < UMBRAL_CONFIANZA:
            etiqueta = "no_se"
        manejador = self._manejadores.get(etiqueta, self._no_se)
        respuesta = manejador(texto, folio, datos)
        respuesta.intencion = etiqueta
        respuesta.confianza = intencion.confianza
        respuesta.folio = respuesta.folio or folio
        return respuesta

    # --- manejadores ---------------------------------------------------

    def _saludo(self, texto, folio, datos):
        return RespuestaAsistente(
            intencion="", confianza=0,
            respuesta=(
                "¡Hola! Soy el asistente de Súper Congelados. Puedo consultar tu "
                "pedido con el folio, explicarte por qué te salió cierta cadena de "
                "frío, buscar productos y resolver dudas de entrega."
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _despedida(self, texto, folio, datos):
        return RespuestaAsistente(
            intencion="", confianza=0,
            respuesta="¡Con gusto! Si necesitas algo más de tu pedido, aquí estoy.",
        )

    def _pedir_folio(self, pregunta):
        return RespuestaAsistente(
            intencion="", confianza=0,
            respuesta=(
                f"Para {pregunta} necesito el folio de tu pedido: son 8 letras y "
                "números (por ejemplo 3FA9C21B) y aparece al terminar la compra."
            ),
            accion="consultar_folio",
        )

    def _no_encontrado(self, folio):
        return RespuestaAsistente(
            intencion="", confianza=0,
            respuesta=f"No encontré el folio {folio} en el sistema. Revisa que esté bien escrito.",
            folio=folio,
            accion="consultar_folio",
        )

    def _rastreo_folio(self, texto, folio, datos):
        if not folio:
            return self._pedir_folio("ver cómo va tu pedido")
        pedido = datos.buscar_pedido(folio)
        if not pedido:
            return self._no_encontrado(folio)
        resumen = resumir_pedido(pedido)
        articulos = ", ".join(
            f"{p.get('cantidad', 1)} × {p.get('nombre', '?')}"
            for p in pedido.get("productos") or []
        )
        respuesta = (
            f"Tu pedido {folio} se registró el {_fecha(pedido.get('creado'))}. "
            f"Viaja en {resumen['cadena_nombre'].lower()} y la entrega está "
            f"prometida: {resumen['slot'] or 'sin slot registrado'}."
        )
        if articulos:
            respuesta += f" Lleva: {articulos}."
        return RespuestaAsistente(
            intencion="", confianza=0, respuesta=respuesta, folio=folio,
            accion="consultar_folio", pedido=resumen,
        )

    def _por_que_cadena(self, texto, folio, datos):
        if not folio:
            # Sin folio no se sabe la decisión, pero sí se puede explicar
            # para qué sirve la cadena que el comprador nombra.
            clave = cadena_mencionada(texto)
            if clave:
                nombre = NOMBRE_CADENA[clave]
                fragmentos = [self.buscador.seccion(nombre)]
                if clave == "hielo_seco" and re.search(r"helad|nieve|paleta", sin_acentos(texto)):
                    fragmentos.append(self.buscador.seccion("Helado con calor"))
                pregunta = f"decirte por qué a TU pedido le tocó {nombre.lower()}"
            else:
                fragmentos = [
                    self.buscador.seccion("Cómo se decide"),
                    self.buscador.seccion("Corregido por reglas"),
                ]
                pregunta = "explicarte la cadena de TU pedido"
            fragmentos = [f for f in fragmentos if f]
            respuesta = self._pedir_folio(pregunta)
            if fragmentos:
                citado = " ".join(f.texto for f in fragmentos)
                respuesta.respuesta = f"{citado} {respuesta.respuesta}"
                respuesta.fuentes = [_fuente(f) for f in fragmentos]
            return respuesta
        pedido = datos.buscar_pedido(folio)
        if not pedido:
            return self._no_encontrado(folio)

        # Todo sale de lo que guardó el recomendador; aquí no se decide nada.
        elegida = NOMBRE_CADENA.get(pedido["cadena"], pedido["cadena"])
        preferida = NOMBRE_CADENA.get(
            pedido["preferido_por_modelo"], pedido["preferido_por_modelo"]
        )
        entradas = pedido.get("entradas") or {}
        contexto = (
            f"({NOMBRE_CATEGORIA.get(entradas.get('categoria'), 'producto')} a "
            f"{_num(entradas.get('temp_requerida_c'))} °C, "
            f"{_num(entradas.get('peso_kg'))} kg, "
            f"{_num(entradas.get('distancia_km'))} km, "
            f"{_num(entradas.get('temperatura_ambiente_c'))} °C de ambiente)"
            if entradas else ""
        )
        if pedido.get("corregido_por_reglas"):
            razones = "; ".join(
                f"{NOMBRE_CADENA.get(d['cadena'], d['cadena']).lower()}: {d['razon']}"
                for d in pedido.get("descartados") or []
            )
            respuesta = (
                f"En el pedido {folio} {contexto} el modelo prefería "
                f"{preferida.lower()}, pero las reglas del negocio lo descartaron "
                f"({razones}). Por eso quedó {elegida.lower()}."
            )
        else:
            respuesta = (
                f"En el pedido {folio} {contexto} el modelo eligió "
                f"{elegida.lower()} con {pedido.get('confianza', 0):.0%} de "
                "confianza y ninguna regla del negocio la descartó."
            )
        return RespuestaAsistente(
            intencion="", confianza=0, respuesta=respuesta, folio=folio,
            accion="consultar_folio", pedido=resumir_pedido(pedido),
        )

    def _pregunta_cadena(self, texto, folio, datos):
        texto_n = sin_acentos(texto)
        clave = cadena_mencionada(texto)
        if clave:
            # Pregunta por una cadena concreta: su descripción y, si pregunta
            # por dinero, también su costo.
            nombre = NOMBRE_CADENA[clave]
            fragmentos = [self.buscador.seccion(nombre)]
            if PIDE_COSTO.search(texto_n):
                fragmentos.insert(0, self.buscador.seccion(f"Costo de la {nombre}")
                                  or self.buscador.seccion(f"Costo del {nombre}"))
        elif PIDE_LISTA.search(texto_n):
            fragmentos = [self.buscador.seccion("Qué cadenas de frío hay")]
        else:
            fragmentos = self.buscador.buscar(texto, k=2)
        fragmentos = [f for f in fragmentos if f]
        if not fragmentos:
            fragmentos = [self.buscador.seccion("Qué cadenas de frío hay")]
            fragmentos = [f for f in fragmentos if f]
        partes = [f.texto for f in fragmentos]
        # La aclaración solo si el chunk citado no la dice ya.
        if not any(f.seccion.startswith("Cómo se decide") for f in fragmentos):
            partes.append(
                "La de tu pedido la elige el recomendador (modelo + reglas) al "
                "llenar tu carrito y los datos de entrega."
            )
        return RespuestaAsistente(
            intencion="", confianza=0, respuesta=" ".join(partes),
            accion="recomendar", fuentes=[_fuente(f) for f in fragmentos],
        )

    def _buscar_producto(self, texto, folio, datos):
        productos = datos.listar_productos()
        if not productos:
            return RespuestaAsistente(
                intencion="", confianza=0,
                respuesta="Todavía no hay productos cargados en la tienda.",
            )
        lista, encontrado, excluidos = filtrar_productos(texto, productos)
        if not lista:
            return RespuestaAsistente(
                intencion="", confianza=0,
                respuesta=(
                    f"Quitando {', '.join(excluidos).lower()} no me queda nada que "
                    "sugerirte en el catálogo."
                ),
                accion="catalogo",
            )
        nombres = ", ".join(f"{p['nombre']} (${p['precio_mxn']:,.2f})" for p in lista)
        aviso = ""
        if excluidos:
            aviso = f"Dejé fuera {', '.join(excluidos).lower()}. "
            if re.search(r"alergi|intoleran", sin_acentos(texto)):
                # El catálogo no trae alérgenos: no se promete lo que no se sabe.
                aviso += (
                    "Ojo: no tengo la lista de alérgenos de cada producto, revisa "
                    "siempre la etiqueta. "
                )
        if encontrado:
            respuesta = f"{aviso}Encontré esto en el catálogo: {nombres}."
        else:
            respuesta = (
                f"{aviso}Te sugiero un poco de cada departamento: {nombres}. "
                "Si buscas algo en particular, dime qué (helado, carne, "
                "mariscos, lácteos…)."
            )
        return RespuestaAsistente(
            intencion="", confianza=0, respuesta=respuesta,
            accion="catalogo", productos=lista,
        )

    def _duda_tienda(self, texto, folio, datos):
        fragmentos = self.buscador.buscar(texto, k=2)
        if not fragmentos:
            return RespuestaAsistente(
                intencion="", confianza=0,
                respuesta=(
                    "No tengo ese dato en la información de la tienda y prefiero no "
                    "inventarlo. Pregúntame por horarios, costos de envío, "
                    "devoluciones, pagos o cuidados de tu pedido."
                ),
            )
        principal = fragmentos[0]
        respuesta = principal.texto
        # El segundo chunk solo se agrega si es casi tan relevante.
        if len(fragmentos) > 1 and fragmentos[1].similitud >= principal.similitud * 0.8:
            respuesta += f" {fragmentos[1].texto}"
            usados = fragmentos
        else:
            usados = [principal]
        return RespuestaAsistente(
            intencion="", confianza=0, respuesta=respuesta,
            fuentes=[_fuente(f) for f in usados],
        )

    def _no_se(self, texto, folio, datos):
        return RespuestaAsistente(
            intencion="", confianza=0,
            respuesta=(
                "Eso se sale de lo que sé. Puedo ayudarte con tu pedido (folio), "
                "la cadena de frío, los productos y las entregas."
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )


def _fuente(fragmento: Fragmento):
    return {
        "documento": fragmento.documento,
        "titulo": fragmento.titulo,
        "seccion": fragmento.seccion,
        "similitud": fragmento.similitud,
    }


@lru_cache(maxsize=1)
def obtener_asistente() -> Asistente:
    """Carga los dos .joblib UNA vez por proceso (no en cada petición)."""
    return Asistente(
        ClasificadorIntenciones(CARPETA_MODELOS / ARCHIVO_MODELO),
        BuscadorCorpus(CARPETA_MODELOS / ARCHIVO_CORPUS),
    )
