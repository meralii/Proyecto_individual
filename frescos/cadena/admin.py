from django.contrib import admin

from .models import Pedido, Producto


@admin.register(Producto)
class ProductoAdmin(admin.ModelAdmin):
    list_display = (
        "nombre", "categoria", "temp_requerida_c", "peso_kg",
        "precio_mxn", "contiene_helado", "stock",
    )
    list_filter = ("categoria", "contiene_helado")
    search_fields = ("nombre", "descripcion")


@admin.register(Pedido)
class PedidoAdmin(admin.ModelAdmin):
    list_display = (
        "folio", "cadena", "preferido_por_modelo", "confianza",
        "corregido_por_reglas", "slot", "creado",
    )
    list_filter = ("cadena", "corregido_por_reglas", "modelo")
    search_fields = ("folio", "motivo")
    readonly_fields = ("folio", "creado")
