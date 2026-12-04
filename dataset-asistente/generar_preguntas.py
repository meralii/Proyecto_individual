"""Genera preguntas_comprador.csv: lo que un comprador del súper de congelados
le escribiría al asistente y la intención que el sistema debe entender.

Las frases base están escritas a mano (variando redacción, con y sin acentos,
con faltas de ortografía comunes y groserías suaves). Las intenciones que
llevan folio se completan con folios al azar del mismo formato que genera
Django (8 caracteres hexadecimales en mayúsculas, ver cadena/models.py).

Intenciones:
    saludo           hola, buenas tardes…
    despedida        gracias, adiós…
    rastreo_folio    estado / dónde está / cuándo llega un pedido
    por_que_cadena   «¿por qué me salió X?» sobre un pedido ya hecho
    pregunta_cadena  dudas de qué cadena conviene o cómo se decide
    buscar_producto  qué venden, si tienen algo, precios
    duda_tienda      horarios, costos, devoluciones, cuidados, pagos (corpus)
    no_se            fuera del dominio de la tienda

Uso:
    python generar_preguntas.py
"""
import csv
import random
from pathlib import Path

CARPETA = Path(__file__).resolve().parent
SEMILLA = 42

SALUDO = [
    "hola", "hola!", "holaa", "buenas", "buenos dias", "buenos días",
    "buenas tardes", "buenas noches", "hey", "que tal", "qué onda",
    "hola asistente", "hola, me ayudas?", "oye", "saludos", "hola buen dia",
    "hi", "hello", "holi", "buen día, una pregunta", "hola qué tal",
    "que hay", "oiga", "hola necesito ayuda", "ayuda", "estás ahí?",
    "hola bot", "buenas, alguien?",
]

DESPEDIDA = [
    "gracias", "muchas gracias", "mil gracias", "adios", "adiós", "bye",
    "hasta luego", "nos vemos", "ok gracias", "listo, gracias", "perfecto gracias",
    "es todo", "eso era todo", "gracias por la ayuda", "va, gracias",
    "chao", "que tengas buen dia", "excelente, gracias", "ya quedó, gracias",
    "sale gracias", "ok bye", "muy amable", "te agradezco", "genial gracias",
]

# {f} se reemplaza por un folio
RASTREO_CON_FOLIO = [
    "donde esta mi pedido {f}", "dónde está mi pedido {f}", "rastrear {f}",
    "rastrear folio {f}", "como va el pedido {f}", "cómo va mi envío {f}",
    "estado del folio {f}", "mi folio es {f}", "folio {f}", "{f}",
    "que paso con mi pedido {f}", "cuando llega {f}", "a que hora llega el pedido {f}",
    "ya salio mi pedido {f}?", "info del pedido {f}", "consulta folio {f}",
    "quiero ver el pedido {f}", "seguimiento {f}", "dame el estatus de {f}",
    "mi pedido {f} no llega", "revisa el folio {f} porfa",
    "{f} donde viene", "que cadena lleva mi pedido {f}",
    "en que horario me entregan el {f}", "a que hora me llega mi pedido {f}",
    "el pedido {f} ya va en camino?", "ver mi compra {f}",
]
RASTREO_SIN_FOLIO = [
    "donde esta mi pedido", "dónde está mi pedido?", "quiero rastrear mi pedido",
    "y mi pedido?", "y mi folio?", "como rastreo mi compra",
    "cuando llega mi pedido", "a que hora llega mi pedido", "estado de mi pedido",
    "quiero ver mi pedido", "consultar folio", "mi pedido no ha llegado",
    "ya va en camino mi pedido?", "seguimiento de mi envio",
    "donde viene mi pedido", "no me ha llegado nada",
    "cuanto falta para que llegue mi pedido",
]

POR_QUE_CON_FOLIO = [
    "por que mi pedido {f} va en hielo seco", "¿por qué me salió camión en {f}?",
    "por que me toco hielera en el {f}", "por que el {f} va en bolsa termica",
    "explicame por que salio esa cadena en {f}", "{f} por que camion refrigerado",
    "por que no me pusieron hielo seco en {f}", "por que cambiaron la cadena del {f}",
    "porque el pedido {f} lleva hielera con gel", "no entiendo la cadena de {f}",
    "por que el sistema eligio eso para {f}", "razon de la cadena del folio {f}",
    "por que corrigieron mi pedido {f}", "por qué se descartó la bolsa en {f}",
    "que motivo tiene la cadena del {f}", "por que me cobran hielo seco en {f}",
    "por que mi pedido {f} necesita camion", "justifica la cadena del {f}",
    "por qué las reglas cambiaron mi pedido {f}",
]
POR_QUE_SIN_FOLIO = [
    "por que me salio hielo seco", "¿por qué me salió camión refrigerado?",
    "por que me toco hielera", "por que mi pedido va en camion",
    "por que me pusieron bolsa termica", "por que el modelo eligio eso",
    "por que me corrigieron la cadena", "no entiendo por que me salio esa cadena",
    "por que no me dejaron bolsa termica", "porque me salio hielo seco si es leche",
    "por que se descarto la hielera", "por que cambiaron lo que dijo el modelo",
    "por qué mi helado va en hielo seco", "que significa corregido por reglas",
    "por que me salio otra cadena distinta a la del modelo",
]

PREGUNTA_CADENA = [
    "que cadenas de frio usan", "qué cadenas de frío manejan?",
    "como deciden la cadena de frio", "cómo eligen el empaque",
    "me conviene hielera o bolsa termica", "que cadena necesito para helado",
    "en que llega el helado si hace calor", "cuanto aguanta la bolsa termica",
    "cuanto dura el hielo seco", "el camion refrigerado va a zonas rurales?",
    "que es el hielo seco", "es peligroso el hielo seco?",
    "la hielera mantiene congelado?", "mi carne va congelada?",
    "que cadena me toca para mariscos", "como funciona el recomendador",
    "quien decide la cadena", "recomiendame una cadena para mi pedido",
    "que cadena me conviene para 10 kg de carne", "puedo elegir la cadena yo?",
    "cuanto peso aguanta la hielera", "que cadena es mas barata",
    "la leche puede ir en hielo seco?", "que pasa si hace mucho calor con mi helado",
    "el modelo de ia decide el envio?", "cuál es la diferencia entre hielera y bolsa",
    "en que me mandan los congelados", "cadena de frio para envio express",
    "necesito camion refrigerado?", "como saben que cadena usar",
]

BUSCAR_PRODUCTO = [
    "que productos tienen", "qué venden?", "tienen helado?", "busco helado de vainilla",
    "tienen camarón", "venden salmon?", "quiero carne para asar", "tienen arrachera",
    "busco pollo congelado", "que lacteos tienen", "tienen queso oaxaca",
    "venden leche", "busco yogur", "tienen verduras congeladas", "papas a la francesa",
    "tienen brocoli", "busco comida preparada", "tienen lasaña", "venden tamales?",
    "algo para la cena", "algo barato", "lo mas economico", "busco paletas",
    "que helados hay", "cuanto cuesta el helado napolitano", "precio del camaron",
    "tienen mariscos?", "quiero hamburguesas", "busco mantequilla",
    "tienen pescado", "muéstrame el catálogo", "que hay de postre",
    "algo para una fiesta", "busco algo congelado", "productos refrigerados",
    "hay stock de helado?", "tienen filete de tilapia",
    # Pedir sugerencias de compra (no es la cadena de frío, es el catálogo)
    "que me recomiendas comprar", "que le puedo comprar a mi hijo",
    "que compro para mis hijos", "que me sugieres comprar", "que puedo comprar",
    "recomiendame algo para comprar", "que le regalo a mi mama",
    "algo para los niños", "que compro para la comida", "que llevo para una carne asada",
    "sugiere algo rico", "que es lo mas vendido", "que les gusta a los niños",
    "tengo antojo de algo dulce", "que compro para el fin de semana",
    "dame ideas de que comprar", "que me llevo hoy", "algo para el desayuno",
    "quiero comprar algo", "que puedo pedir", "que productos me recomiendas",
    "que compro para cenar", "algo saludable", "que hay para botanear",
]

DUDA_TIENDA = [
    "a que hora entregan", "cuales son los horarios de entrega", "entregan en domingo?",
    "que es envio express", "que diferencia hay entre express y mismo dia",
    "como funcionan los pedidos programados", "cuanto cuesta el envio",
    "por que me cobran extra", "cuanto cuesta el hielo seco", "costo del camion refrigerado",
    "puedo devolver un producto", "mi helado llego derretido", "llego descongelado que hago",
    "politica de devoluciones", "me reembolsan si llega caliente?",
    "que hago al recibir mi pedido", "como guardo los congelados al llegar",
    "puedo volver a congelar la carne", "como pago", "aceptan tarjeta?",
    "donde veo mi folio", "como hago un pedido", "que pasa si no estoy en casa",
    "cuanto tiempo me esperan", "entregan en zona rural?", "hasta que hora reciben pedidos",
    "si pido tarde llega mañana?", "que es el slot de entrega", "cubren la periferia?",
    "como cancelo mi pedido", "que hago con el hielo seco al recibir",
    "me pueden dejar el pedido con el vecino", "el precio incluye iva?",
]

NO_SE = [
    "cual es el clima en marte", "receta de pastel", "quien gano el partido",
    "cuentame un chiste", "cual es la capital de francia", "como hago la tarea de mate",
    "recomiendame una pelicula", "que hora es en japon", "como programo en python",
    "cuanto es 2 mas 2", "quien es el presidente", "como arreglo mi carro",
    "pon musica", "eres una persona?", "como bajo de peso", "que opinas de la politica",
    "escribe un poema", "como invierto en bolsa", "hazme un ensayo",
    "eres tonto", "no sirves para nada", "asdfgh", "jajaja", "????",
    "que signo eres", "como se hace una bomba de humo", "traduce hello al chino",
    "quien invento el internet", "dame el numero de soporte de netflix",
    "cuanto mide la torre eiffel", "me aburro",
]


def folio(azar):
    return "".join(azar.choice("0123456789ABCDEF") for _ in range(8))


def con_folios(plantillas, azar, repeticiones=2):
    """Cada plantilla con {f} se usa con varios folios distintos (y a veces
    en minúsculas, como lo escribe la gente)."""
    filas = []
    for plantilla in plantillas:
        for _ in range(repeticiones):
            f = folio(azar)
            if azar.random() < 0.25:
                f = f.lower()
            filas.append(plantilla.format(f=f))
    return filas


def main():
    azar = random.Random(SEMILLA)
    filas = []

    def agregar(textos, intencion):
        filas.extend((t, intencion) for t in textos)

    agregar(SALUDO, "saludo")
    agregar(DESPEDIDA, "despedida")
    agregar(con_folios(RASTREO_CON_FOLIO, azar) + RASTREO_SIN_FOLIO, "rastreo_folio")
    agregar(con_folios(POR_QUE_CON_FOLIO, azar) + POR_QUE_SIN_FOLIO, "por_que_cadena")
    agregar(PREGUNTA_CADENA, "pregunta_cadena")
    agregar(BUSCAR_PRODUCTO, "buscar_producto")
    agregar(DUDA_TIENDA, "duda_tienda")
    agregar(NO_SE, "no_se")

    azar.shuffle(filas)
    salida = CARPETA / "preguntas_comprador.csv"
    with salida.open("w", newline="", encoding="utf-8") as archivo:
        escritor = csv.writer(archivo)
        escritor.writerow(["texto", "intencion"])
        escritor.writerows(filas)

    print(f"{len(filas)} preguntas guardadas en {salida}")
    conteo = {}
    for _, intencion in filas:
        conteo[intencion] = conteo.get(intencion, 0) + 1
    for intencion, n in sorted(conteo.items(), key=lambda x: -x[1]):
        print(f"  {intencion:16s} {n}")


if __name__ == "__main__":
    main()
