"""Rutas del proyecto frescos.

/admin/   → panel de administración (productos y pedidos)
/cadena/  → formulario HTML y API JSON del recomendador de cadena de frío
"""
from django.contrib import admin
from django.urls import include, path

urlpatterns = [
    path("admin/", admin.site.urls),
    path("cadena/", include("cadena.urls")),
]
