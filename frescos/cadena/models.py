import uuid

from django.db import models

CATEGORIAS = [
    ("helado", "Helado"),
    ("carnes", "Carnes"),
    ("mariscos", "Mariscos"),
    ("lacteos", "Lácteos"),
    ("verduras_congeladas", "Verduras congeladas"),
    ("comida_preparada", "Comida preparada"),
]

CADENAS = [
    ("bolsa_termica", "Bolsa térmica"),
    ("hielera_gel", "Hielera con gel"),
    ("hielo_seco", "Hielo seco"),
    ("camion_refrigerado", "Camión refrigerado"),
]


def generar_folio():
    """8 caracteres hexadecimales en mayúsculas, p. ej. 3FA9C21B."""
    return uuid.uuid4().hex[:8].upper()


class Producto(models.Model):
    """Catálogo del súper de congelados."""

    nombre = models.CharField(max_length=120)
    categoria = models.CharField(max_length=30, choices=CATEGORIAS)
    temp_requerida_c = models.FloatField(help_text="Temperatura de conservación (°C)")
    peso_kg = models.FloatField()
    volumen_l = models.FloatField()
    precio_mxn = models.DecimalField(max_digits=10, decimal_places=2)
    contiene_helado = models.BooleanField(default=False)
    stock = models.PositiveIntegerField(default=0)
    descripcion = models.TextField(blank=True)

    class Meta:
        ordering = ["categoria", "nombre"]

    def __str__(self):
        return f"{self.nombre} ({self.temp_requerida_c:g} °C)"

    def a_dict(self):
        return {
            "id": self.id,
            "nombre": self.nombre,
            "categoria": self.categoria,
            "categoria_nombre": self.get_categoria_display(),
            "temp_requerida_c": self.temp_requerida_c,
            "peso_kg": self.peso_kg,
            "volumen_l": self.volumen_l,
            "precio_mxn": float(self.precio_mxn),
            "contiene_helado": self.contiene_helado,
            "stock": self.stock,
            "descripcion": self.descripcion,
        }


class Pedido(models.Model):
    """Registro de cada recomendación: entradas, decisión del modelo y de las reglas."""

    folio = models.CharField(
        max_length=8, unique=True, default=generar_folio, editable=False
    )
    productos = models.JSONField(
        default=list, blank=True,
        help_text="Lista [{id, nombre, cantidad}] tomada del carrito",
    )
    entradas = models.JSONField(help_text="Los 12 campos que recibió el modelo")
    modelo = models.CharField(max_length=20, default="arbol")
    cadena = models.CharField(max_length=30, choices=CADENAS)
    preferido_por_modelo = models.CharField(max_length=30, choices=CADENAS)
    confianza = models.FloatField()
    corregido_por_reglas = models.BooleanField(default=False)
    motivo = models.TextField()
    ranking = models.JSONField(default=list)
    descartados = models.JSONField(default=list)
    plan = models.JSONField(default=dict, help_text="Plan de la cadena con el slot")
    proceso = models.JSONField(default=list, help_text="Pasos 1-6 del recomendador")
    creado = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-creado"]

    def __str__(self):
        return f"{self.folio} → {self.cadena}"

    def a_dict(self):
        """Misma forma que la respuesta de POST /cadena/api/recomendar/."""
        return {
            "folio": self.folio,
            "cadena": self.cadena,
            "motivo": self.motivo,
            "modelo": self.modelo,
            "preferido_por_modelo": self.preferido_por_modelo,
            "confianza": self.confianza,
            "corregido_por_reglas": self.corregido_por_reglas,
            "ranking": self.ranking,
            "descartados": self.descartados,
            "proceso": self.proceso,
            "plan": self.plan,
            "entradas": self.entradas,
            "productos": self.productos,
            "creado": self.creado.isoformat(),
        }

    @property
    def slot(self):
        return (self.plan or {}).get("slot", {}).get("texto", "")
