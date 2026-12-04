import 'dart:convert';
import 'dart:io';

import 'package:app_congelados/models/producto.dart';
import 'package:app_congelados/models/recomendacion.dart';
import 'package:app_congelados/services/api_service.dart';
import 'package:app_congelados/state/carrito.dart';
import 'package:app_congelados/widgets/tarjeta_slot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Respuesta REAL de POST /cadena/api/recomendar/ guardada desde el backend
/// (lácteos a 4 °C: el modelo prefería hielo_seco y las reglas lo corrigieron).
Map<String, dynamic> respuestaReal() =>
    jsonDecode(File('test/respuesta_corregida.json').readAsStringSync())
        as Map<String, dynamic>;

const productoJson = {
  'id': 1,
  'nombre': 'Helado de vainilla 1 L',
  'categoria': 'helado',
  'categoria_nombre': 'Helado',
  'temp_requerida_c': -20.0,
  'peso_kg': 0.55,
  'volumen_l': 1.1,
  'precio_mxn': 89.0,
  'contiene_helado': true,
  'stock': 40,
  'descripcion': 'Helado cremoso',
};

void main() {
  group('fromJson', () {
    test('Producto.fromJson lee el catálogo', () {
      final p = Producto.fromJson(productoJson);
      expect(p.id, 1);
      expect(p.categoria, 'helado');
      expect(p.tempRequeridaC, -20);
      expect(p.contieneHelado, isTrue);
      expect(p.congelado, isTrue);
      expect(p.precioMxn, 89.0);
    });

    test('Recomendacion.fromJson lee la respuesta real del backend', () {
      final r = Recomendacion.fromJson(respuestaReal());
      expect(r.folio.length, 8);
      expect(r.preferidoPorModelo, 'hielo_seco');
      expect(r.corregidoPorReglas, isTrue);
      expect(r.cadena, isNot('hielo_seco'));
      expect(r.ranking.length, 4);
      expect(r.descartados.first.cadena, 'hielo_seco');
      expect(r.razonCorreccion, contains('congelaría'));
      expect(r.proceso.length, 6);
      expect(r.plan.slot.texto, isNotEmpty);
      expect(r.plan.slot.texto, 'Hoy de 12:00 a 14:00');
      expect(r.entradas['categoria'], 'lacteos');
    });
  });

  group('ApiService', () {
    test('recomendar manda el carrito y lee la respuesta 201', () async {
      late Map<String, dynamic> enviado;
      final cliente = MockClient((peticion) async {
        enviado = jsonDecode(peticion.body) as Map<String, dynamic>;
        return http.Response.bytes(
          utf8.encode(jsonEncode(respuestaReal())),
          201,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = ApiService('http://servidor', cliente: cliente);
      final r = await api.recomendar(
        carrito: {1: 2, 12: 1},
        entrega: const DatosEntrega(
          direccion: 'Av. Madero Poniente 500, Centro, Morelia, Michoacán',
          trafico: 'alto',
        ),
      );
      expect(enviado['productos'], [
        {'id': 1, 'cantidad': 2},
        {'id': 12, 'cantidad': 1},
      ]);
      expect(enviado['direccion'], contains('Madero'));
      expect(enviado.containsKey('distancia_km'), isFalse);
      expect(enviado.containsKey('prioridad'), isFalse);
      expect(enviado.containsKey('cliente_disponible_min'), isFalse);
      expect(r.corregidoPorReglas, isTrue);
    });

    test('un 400 muestra el "error" del backend', () async {
      final cliente = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': 'faltan campos',
            'campos': ['trafico'],
          }),
          400,
        ),
      );
      final api = ApiService('http://servidor', cliente: cliente);
      expect(
        () => api.pedido('ABC12345'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.mensaje, 'mensaje', 'faltan campos: trafico')
              .having((e) => e.status, 'status', 400),
        ),
      );
    });

    test('un 404 de folio se traduce a ApiException', () async {
      final cliente = MockClient((peticion) async {
        expect(peticion.url.path, '/cadena/api/pedidos/ABCD1234/');
        return http.Response(
          jsonEncode({'error': 'no existe el pedido con folio ABCD1234'}),
          404,
        );
      });
      final api = ApiService('http://servidor', cliente: cliente);
      expect(
        () => api.pedido(' abcd1234 '),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 404)),
      );
    });

    test('sin conexión da un mensaje entendible', () async {
      final cliente = MockClient((_) async {
        throw const SocketException('sin red');
      });
      final api = ApiService('http://10.0.2.2:8000', cliente: cliente);
      expect(
        () => api.productos(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.mensaje,
            'mensaje',
            contains('No se pudo conectar'),
          ),
        ),
      );
    });
  });

  test('Carrito suma cantidades y total', () {
    final carrito = Carrito();
    final helado = Producto.fromJson(productoJson);
    carrito.agregar(helado);
    carrito.agregar(helado, 2);
    expect(carrito.cantidades, {1: 3});
    expect(carrito.totalMxn, closeTo(267, 0.001));
    carrito.cambiarCantidad(1, 0);
    expect(carrito.vacio, isTrue);
  });

  testWidgets('TarjetaSlot muestra el texto del slot', (tester) async {
    final r = Recomendacion.fromJson(respuestaReal());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TarjetaSlot(slot: r.plan.slot)),
      ),
    );
    expect(find.text(r.plan.slot.texto), findsOneWidget);
  });
}
