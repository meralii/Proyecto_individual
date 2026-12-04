import json

from django.test import TestCase

from .cadenas import CADENAS, calcular_slot, crear_cadena
from .models import Pedido, Producto
from .reglas import es_posible, minutos_traslado, razon_imposible

# Pedido sencillo que cualquier cadena puede llevar: cerca, ligero, refrigerado.
BASE = {
    "distancia_km": 3.5,       # 6 min con tráfico bajo
    "peso_kg": 2.0,
    "volumen_l": 4.0,
    "temp_requerida_c": 4,
    "temperatura_ambiente_c": 22,
    "num_articulos": 2,
    "valor_mxn": 200,
    "hora_salida": 10,
    "contiene_helado": 0,
    "categoria": "carnes",
    "zona_destino": "centro",
    "trafico": "bajo",
}

# Caso real: el árbol prefiere hielo_seco para lácteos a 4 °C (ver docs/caso_correccion.md)
LACTEOS_HIELO_SECO = {
    "distancia_km": 28, "peso_kg": 4, "volumen_l": 4.2, "temp_requerida_c": 4,
    "temperatura_ambiente_c": 30, "num_articulos": 4, "valor_mxn": 480,
    "hora_salida": 10, "contiene_helado": 0,
    "categoria": "lacteos", "zona_destino": "periferia", "trafico": "alto",
}


def pedido(**cambios):
    datos = dict(BASE)
    datos.update(cambios)
    return datos


class ReglasTests(TestCase):
    def test_minutos_traslado_usa_velocidad_por_trafico(self):
        self.assertAlmostEqual(minutos_traslado(pedido(distancia_km=35, trafico="bajo")), 60)
        self.assertAlmostEqual(minutos_traslado(pedido(distancia_km=25, trafico="medio")), 60)
        self.assertAlmostEqual(minutos_traslado(pedido(distancia_km=15, trafico="alto")), 60)

    def test_pedido_base_es_posible_para_bolsa_y_hielera(self):
        self.assertTrue(es_posible("bolsa_termica", BASE))
        self.assertTrue(es_posible("hielera_gel", BASE))
        self.assertTrue(es_posible("camion_refrigerado", BASE))

    def test_autonomia_con_margen(self):
        # 10 km en tráfico alto = 40 min; +15 = 55 > 30 de la bolsa
        p = pedido(distancia_km=10, trafico="alto")
        self.assertIn("autonomía", razon_imposible("bolsa_termica", p))
        self.assertTrue(es_posible("hielera_gel", p))

    def test_peso_maximo(self):
        p = pedido(peso_kg=12)
        self.assertIn("peso", razon_imposible("bolsa_termica", p))
        self.assertTrue(es_posible("hielera_gel", p))

    def test_volumen_maximo(self):
        p = pedido(volumen_l=30)
        self.assertIn("volumen", razon_imposible("bolsa_termica", p))
        self.assertTrue(es_posible("hielera_gel", p))

    def test_bolsa_no_sostiene_congelado(self):
        p = pedido(temp_requerida_c=-18)
        self.assertIn("congelado", razon_imposible("bolsa_termica", p))
        self.assertTrue(es_posible("hielera_gel", p))

    def test_helado_con_calor_solo_hielo_seco_o_camion(self):
        p = pedido(temp_requerida_c=-18, contiene_helado=1, temperatura_ambiente_c=33)
        self.assertIn("helado", razon_imposible("hielera_gel", p))
        self.assertTrue(es_posible("hielo_seco", p))
        self.assertTrue(es_posible("camion_refrigerado", p))
        # A 25 °C la hielera sí sirve
        self.assertTrue(es_posible("hielera_gel", pedido(
            temp_requerida_c=-18, contiene_helado=1, temperatura_ambiente_c=25,
        )))

    def test_hielo_seco_no_para_producto_refrigerado(self):
        self.assertIn("congelaría", razon_imposible("hielo_seco", pedido(temp_requerida_c=4)))
        self.assertTrue(es_posible("hielo_seco", pedido(temp_requerida_c=-18)))

    def test_rural_largo_solo_camion(self):
        # 40 km en tráfico medio = 96 min; 60 km = 144 min (> 120)
        p = pedido(zona_destino="rural", distancia_km=60, trafico="medio",
                   temp_requerida_c=-18)
        self.assertIn("rural", razon_imposible("hielo_seco", p))
        self.assertTrue(es_posible("camion_refrigerado", p))

    def test_razon_none_si_es_posible(self):
        self.assertIsNone(razon_imposible("camion_refrigerado", BASE))


class SlotTests(TestCase):
    def test_ventana_de_dos_horas_desde_la_llegada(self):
        # 13 h + 100 min (≈ 2 h) → 15-17
        slot = calcular_slot(pedido(hora_salida=13), 100)
        self.assertEqual((slot["inicio"], slot["fin"]), ("15:00", "17:00"))
        self.assertEqual(slot["texto"], "Hoy de 15:00 a 17:00")
        # 13 h + 20 min (≈ 0 h) → 13-15
        slot = calcular_slot(pedido(hora_salida=13), 20)
        self.assertEqual((slot["hora_inicio"], slot["hora_fin"]), (13, 15))
        self.assertFalse(slot["dia_siguiente"])

    def test_despues_de_las_21_pasa_al_dia_siguiente(self):
        # 18 h + 60 min → 19-21: todavía es hoy
        self.assertFalse(calcular_slot(pedido(hora_salida=18), 60)["dia_siguiente"])
        # 20 h + 30 min → 20-22: se pasa de las 21 h
        slot = calcular_slot(pedido(hora_salida=20), 30)
        self.assertTrue(slot["dia_siguiente"])
        self.assertEqual((slot["inicio"], slot["fin"]), ("09:00", "12:00"))
        self.assertEqual(slot["dia"], "mañana")

    def test_slot_no_depende_de_prioridad_ni_espera(self):
        slot = calcular_slot(pedido(hora_salida=10), 45)
        self.assertNotIn("tipo", slot)
        self.assertNotIn("dentro_de_espera", slot)

    def test_cada_estrategia_arma_su_plan(self):
        indicaciones = set()
        for nombre in CADENAS:
            plan = crear_cadena(nombre).planear(BASE)
            self.assertEqual(plan["cadena"], nombre)
            for clave in ("minutos", "empaque", "margen_autonomia_min",
                          "costo_extra_mxn", "indicacion", "slot"):
                self.assertIn(clave, plan)
            indicaciones.add(plan["indicacion"])
        self.assertEqual(len(indicaciones), 4)
        self.assertIn("guantes", crear_cadena("hielo_seco").planear(BASE)["indicacion"])


class ApiTests(TestCase):
    fixtures = ["productos"]

    def post(self, datos):
        return self.client.post(
            "/cadena/api/recomendar/",
            data=json.dumps(datos),
            content_type="application/json",
        )

    def test_formulario_html(self):
        respuesta = self.client.get("/cadena/")
        self.assertEqual(respuesta.status_code, 200)
        self.assertContains(respuesta, "Recomendar cadena de frío")

    def test_lista_y_busqueda_de_productos(self):
        todos = self.client.get("/cadena/api/productos/").json()
        self.assertEqual(todos["total"], 20)
        helados = self.client.get("/cadena/api/productos/?categoria=helado").json()
        self.assertTrue(all(p["categoria"] == "helado" for p in helados["productos"]))
        busqueda = self.client.get("/cadena/api/productos/?q=camar").json()
        self.assertEqual(busqueda["total"], 1)

    def test_detalle_producto_y_404(self):
        self.assertEqual(self.client.get("/cadena/api/productos/1/").json()["id"], 1)
        respuesta = self.client.get("/cadena/api/productos/999/")
        self.assertEqual(respuesta.status_code, 404)
        self.assertIn("error", respuesta.json())

    def test_post_crea_pedido_con_folio_y_slot(self):
        respuesta = self.post(BASE)
        self.assertEqual(respuesta.status_code, 201)
        cuerpo = respuesta.json()
        self.assertEqual(len(cuerpo["folio"]), 8)
        self.assertEqual(cuerpo["folio"], cuerpo["folio"].upper())
        self.assertIn(cuerpo["cadena"], CADENAS)
        self.assertIn("slot", cuerpo["plan"])
        self.assertEqual(len(cuerpo["proceso"]), 6)
        self.assertIn("confianza", cuerpo)
        self.assertTrue(Pedido.objects.filter(folio=cuerpo["folio"]).exists())

    def test_post_corregido_por_reglas(self):
        cuerpo = self.post(LACTEOS_HIELO_SECO).json()
        self.assertEqual(cuerpo["preferido_por_modelo"], "hielo_seco")
        self.assertTrue(cuerpo["corregido_por_reglas"])
        self.assertNotEqual(cuerpo["cadena"], "hielo_seco")
        self.assertEqual(cuerpo["descartados"][0]["cadena"], "hielo_seco")
        self.assertIn("congelaría", cuerpo["descartados"][0]["razon"])
        self.assertIn("congelaría", cuerpo["motivo"])

    def test_post_con_productos_calcula_campos(self):
        datos = {k: v for k, v in BASE.items() if k not in (
            "peso_kg", "volumen_l", "num_articulos", "valor_mxn",
            "temp_requerida_c", "contiene_helado", "categoria",
        )}
        datos["productos"] = [{"id": 1, "cantidad": 2}, {"id": 12, "cantidad": 1}]
        respuesta = self.post(datos)
        self.assertEqual(respuesta.status_code, 201)
        entradas = respuesta.json()["entradas"]
        helado = Producto.objects.get(pk=1)
        leche = Producto.objects.get(pk=12)
        self.assertAlmostEqual(entradas["peso_kg"], helado.peso_kg * 2 + leche.peso_kg)
        self.assertEqual(entradas["num_articulos"], 3)
        self.assertEqual(entradas["temp_requerida_c"], helado.temp_requerida_c)
        self.assertEqual(entradas["categoria"], "helado")
        self.assertEqual(entradas["contiene_helado"], 1)
        self.assertEqual(len(respuesta.json()["productos"]), 2)

    def test_campo_explicito_tiene_prioridad_sobre_carrito(self):
        datos = dict(BASE, productos=[{"id": 1, "cantidad": 1}], peso_kg=9.5)
        entradas = self.post(datos).json()["entradas"]
        self.assertEqual(entradas["peso_kg"], 9.5)

    def test_get_por_folio(self):
        folio = self.post(BASE).json()["folio"]
        respuesta = self.client.get(f"/cadena/api/pedidos/{folio}/")
        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta.json()["folio"], folio)
        self.assertIn("slot", respuesta.json()["plan"])
        # El folio se acepta en minúsculas
        self.assertEqual(
            self.client.get(f"/cadena/api/pedidos/{folio.lower()}/").status_code, 200
        )
        self.assertEqual(self.client.get("/cadena/api/pedidos/NOEXISTE/").status_code, 404)

    def test_errores_400(self):
        respuesta = self.client.post(
            "/cadena/api/recomendar/", data="no es json", content_type="application/json"
        )
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["error"], "el cuerpo debe ser JSON")

        incompleto = dict(BASE)
        del incompleto["trafico"]
        respuesta = self.post(incompleto)
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["campos"], ["trafico"])

        respuesta = self.post(dict(BASE, peso_kg="mucho"))
        self.assertEqual(respuesta.status_code, 400)
        self.assertIn("peso_kg", respuesta.json()["error"])

        respuesta = self.post(dict(BASE, modelo="red"))
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["error"], "modelo desconocido")

        respuesta = self.post(dict(BASE, zona_destino="luna"))
        self.assertEqual(respuesta.status_code, 400)

        respuesta = self.post(dict(BASE, productos=[{"id": 999, "cantidad": 1}]))
        self.assertEqual(respuesta.status_code, 400)
        self.assertIn("999", respuesta.json()["error"])
