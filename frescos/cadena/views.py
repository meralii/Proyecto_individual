import json

from django.db.models import Q
from django.http import JsonResponse
from django.shortcuts import render
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

from .asistente import FuenteDatos, obtener_asistente
from .cadenas import crear_cadena
from .ubicacion import ErrorUbicacion, ServicioNoDisponible, calcular_entrega
from .models import Pedido, Producto
from .recomendador import (
    CAMPOS,
    CAMPOS_NUMERICOS,
    MODELOS,
    modelos_disponibles,
    obtener_recomendador,
)

# Valores válidos de los campos de texto (los mismos del dataset)
OPCIONES_TEXTO = {
    "categoria": [
        "helado", "carnes", "mariscos", "lacteos",
        "verduras_congeladas", "comida_preparada",
    ],
    "zona_destino": ["centro", "periferia", "rural"],
    "trafico": ["bajo", "medio", "alto"],
}


def responder(datos, status=200):
    """JsonResponse con acentos legibles (ensure_ascii=False)."""
    return JsonResponse(
        datos,
        status=status,
        safe=isinstance(datos, dict),
        json_dumps_params={"ensure_ascii": False},
    )


def formulario_recomendar(request):
    """Página HTML para probar el modelo desde el navegador."""
    return render(
        request,
        "cadena/recomendar.html",
        {"modelos": modelos_disponibles()},
    )


# ---------------------------------------------------------------- catálogo

@require_GET
def lista_productos(request):
    productos = Producto.objects.all()
    q = request.GET.get("q", "").strip()
    categoria = request.GET.get("categoria", "").strip()
    if q:
        productos = productos.filter(
            Q(nombre__icontains=q) | Q(descripcion__icontains=q)
        )
    if categoria:
        productos = productos.filter(categoria=categoria)
    datos = [p.a_dict() for p in productos]
    return responder({"total": len(datos), "productos": datos})


@require_GET
def detalle_producto(request, producto_id):
    try:
        producto = Producto.objects.get(pk=producto_id)
    except Producto.DoesNotExist:
        return responder({"error": f"no existe el producto {producto_id}"}, status=404)
    return responder(producto.a_dict())


# ---------------------------------------------------------------- carrito

class ErrorCarrito(ValueError):
    pass


def resumir_carrito(items):
    """Calcula los campos del pedido a partir de [{id, cantidad}] del catálogo.

    Devuelve (campos_calculados, productos_guardados).
    """
    if not isinstance(items, list) or not items:
        raise ErrorCarrito("productos debe ser una lista con al menos un elemento")

    lineas = []
    for item in items:
        if not isinstance(item, dict) or "id" not in item:
            raise ErrorCarrito("cada producto debe traer id y cantidad")
        try:
            cantidad = int(item.get("cantidad", 1))
        except (TypeError, ValueError):
            raise ErrorCarrito(f"la cantidad del producto {item['id']} debe ser un entero")
        if cantidad < 1:
            raise ErrorCarrito(f"la cantidad del producto {item['id']} debe ser mayor a 0")
        try:
            producto = Producto.objects.get(pk=item["id"])
        except (Producto.DoesNotExist, ValueError, TypeError):
            raise ErrorCarrito(f"no existe el producto {item['id']}")
        lineas.append((producto, cantidad))

    # La categoría dominante es la del producto más frío del carrito:
    # es la que manda sobre la cadena de frío.
    mas_frio = min(lineas, key=lambda linea: linea[0].temp_requerida_c)[0]
    campos = {
        "peso_kg": round(sum(p.peso_kg * c for p, c in lineas), 2),
        "volumen_l": round(sum(p.volumen_l * c for p, c in lineas), 2),
        "num_articulos": sum(c for _, c in lineas),
        "valor_mxn": round(sum(float(p.precio_mxn) * c for p, c in lineas), 2),
        "temp_requerida_c": mas_frio.temp_requerida_c,
        "contiene_helado": int(any(p.contiene_helado for p, _ in lineas)),
        "categoria": mas_frio.categoria,
    }
    guardados = [
        {
            "id": p.id,
            "nombre": p.nombre,
            "cantidad": c,
            "precio_mxn": float(p.precio_mxn),
        }
        for p, c in lineas
    ]
    return campos, guardados


# ---------------------------------------------------------------- recomendar

@csrf_exempt
@require_POST
def recomendar(request):
    try:
        cuerpo = json.loads(request.body)
    except (json.JSONDecodeError, UnicodeDecodeError):
        return responder({"error": "el cuerpo debe ser JSON"}, status=400)
    if not isinstance(cuerpo, dict):
        return responder({"error": "el cuerpo debe ser un objeto JSON"}, status=400)

    modelo_id = cuerpo.pop("modelo", "arbol") or "arbol"
    if modelo_id not in MODELOS:
        return responder(
            {
                "error": "modelo desconocido",
                "modelos": list(MODELOS.keys()),
            },
            status=400,
        )

    # Si llega el carrito, el backend calcula los campos del producto.
    # Lo que venga explícito en el JSON tiene prioridad.
    productos_guardados = []
    if "productos" in cuerpo:
        try:
            calculados, productos_guardados = resumir_carrito(cuerpo.pop("productos"))
        except ErrorCarrito as error:
            return responder({"error": str(error)}, status=400)
        for campo, valor in calculados.items():
            cuerpo.setdefault(campo, valor)

    # Si llega la dirección, el backend calcula distancia, temperatura de hoy,
    # hora de salida y zona (cadena/ubicacion.py). Lo explícito tiene prioridad.
    entrega = None
    if "direccion" in cuerpo:
        direccion = cuerpo.pop("direccion")
        if not isinstance(direccion, str):
            return responder({"error": "direccion debe ser texto"}, status=400)
        try:
            entrega = calcular_entrega(direccion)
        except ErrorUbicacion as error:
            return responder({"error": str(error)}, status=400)
        except ServicioNoDisponible:
            return responder(
                {"error": "no se pudo consultar el mapa para ubicar la dirección; intenta de nuevo"},
                status=503,
            )
        for campo, valor in entrega.campos_modelo().items():
            cuerpo.setdefault(campo, valor)

    faltantes = [campo for campo in CAMPOS if campo not in cuerpo]
    if faltantes:
        return responder({"error": "faltan campos", "campos": faltantes}, status=400)

    try:
        for campo in CAMPOS_NUMERICOS:
            cuerpo[campo] = float(cuerpo[campo])
    except (TypeError, ValueError):
        return responder(
            {"error": f"el campo {campo} debe ser un número"},
            status=400,
        )

    for campo, opciones in OPCIONES_TEXTO.items():
        if cuerpo[campo] not in opciones:
            return responder(
                {
                    "error": f"valor inválido en {campo}: {cuerpo[campo]!r}",
                    "opciones": opciones,
                },
                status=400,
            )

    entradas = {campo: cuerpo[campo] for campo in CAMPOS}

    try:
        recomendador = obtener_recomendador(modelo_id)
        resultado = recomendador.explicar(entradas)
    except FileNotFoundError as error:
        return responder({"error": str(error)}, status=503)

    plan = crear_cadena(resultado.cadena).planear(entradas)
    if entrega is not None:
        # Se guarda dentro del plan (JSONField): no requiere migración.
        plan["destino"] = entrega.a_dict()

    pedido = Pedido.objects.create(
        productos=productos_guardados,
        entradas=entradas,
        modelo=resultado.modelo,
        cadena=resultado.cadena,
        preferido_por_modelo=resultado.preferido_por_modelo,
        confianza=resultado.confianza,
        corregido_por_reglas=resultado.corregido_por_reglas,
        motivo=resultado.motivo,
        ranking=resultado.ranking,
        descartados=resultado.descartados,
        plan=plan,
        proceso=resultado.proceso,
    )

    respuesta = resultado.a_dict()
    respuesta["plan"] = plan
    respuesta["folio"] = pedido.folio
    respuesta["entradas"] = entradas
    respuesta["productos"] = productos_guardados
    respuesta["creado"] = pedido.creado.isoformat()
    return responder(respuesta, status=201)


# ---------------------------------------------------------------- consulta

@require_GET
def detalle_pedido(request, folio):
    try:
        pedido = Pedido.objects.get(folio=folio.strip().upper())
    except Pedido.DoesNotExist:
        return responder({"error": f"no existe el pedido con folio {folio}"}, status=404)
    datos = pedido.a_dict()
    datos["modelo_nombre"] = MODELOS.get(pedido.modelo, {}).get("nombre", pedido.modelo)
    return responder(datos)


# ---------------------------------------------------------------- asistente

class DatosDesdeBase(FuenteDatos):
    """Datos vivos para el asistente, leídos con el ORM en cada pregunta."""

    def buscar_pedido(self, folio):
        pedido = Pedido.objects.filter(folio=folio.strip().upper()).first()
        return pedido.a_dict() if pedido else None

    def listar_productos(self):
        return [p.a_dict() for p in Producto.objects.all()]


@csrf_exempt
@require_POST
def asistente(request):
    """POST {"mensaje": "..."} → {"intencion", "respuesta", ...}.

    La vista no entrena ni decide la cadena: carga el asistente (una vez por
    proceso), le inyecta los datos de la base y devuelve su respuesta.
    """
    try:
        cuerpo = json.loads(request.body)
    except (json.JSONDecodeError, UnicodeDecodeError):
        return responder({"error": "el cuerpo debe ser JSON"}, status=400)
    if not isinstance(cuerpo, dict):
        return responder({"error": "el cuerpo debe ser un objeto JSON"}, status=400)

    mensaje = cuerpo.get("mensaje", cuerpo.get("texto", ""))
    if not isinstance(mensaje, str):
        return responder({"error": "mensaje debe ser texto"}, status=400)
    if len(mensaje) > 500:
        return responder({"error": "el mensaje no puede pasar de 500 caracteres"}, status=400)

    try:
        bot = obtener_asistente()
    except FileNotFoundError as error:
        return responder({"error": str(error)}, status=503)

    salida = bot.responder(mensaje, DatosDesdeBase())
    return responder(salida.a_dict())
