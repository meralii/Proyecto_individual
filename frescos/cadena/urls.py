from django.urls import path

from . import views

urlpatterns = [
    path("", views.formulario_recomendar, name="inicio"),
    path("api/productos/", views.lista_productos, name="productos"),
    path("api/productos/<int:producto_id>/", views.detalle_producto, name="producto"),
    path("api/recomendar/", views.recomendar, name="recomendar"),
    path("api/pedidos/<str:folio>/", views.detalle_pedido, name="pedido"),
    path("api/asistente/", views.asistente, name="asistente"),
]
