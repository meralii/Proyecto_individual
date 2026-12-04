import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/asistente.dart';
import '../models/producto.dart';
import '../models/recomendacion.dart';

/// Error que la UI puede mostrar tal cual.
class ApiException implements Exception {
  const ApiException(this.mensaje, {this.status});

  final String mensaje;
  final int? status;

  @override
  String toString() => mensaje;
}

/// Datos de entrega que captura el usuario. Con la dirección, el backend
/// calcula distancia, temperatura de hoy, hora de salida y zona; con el
/// carrito, peso, volumen, temperatura del producto y categoría.
class DatosEntrega {
  const DatosEntrega({
    required this.direccion,
    required this.trafico,
  });

  final String direccion;
  final String trafico;

  Map<String, dynamic> toJson() => {
    'direccion': direccion.trim(),
    'trafico': trafico,
  };
}

/// Repositorio: el ÚNICO lugar de la app que usa `http`.
///
/// Las pantallas piden datos (productos, recomendaciones, pedidos) sin saber
/// de URLs, códigos de estado ni JSON.
class ApiService {
  ApiService(this.baseUrl, {http.Client? cliente})
    : _cliente = cliente ?? http.Client();

  final String baseUrl;
  final http.Client _cliente;

  static const Duration timeout = Duration(seconds: 10);

  /// Recomendar con dirección consulta mapa, ruta y clima en el servidor.
  static const Duration timeoutRecomendar = Duration(seconds: 30);

  Uri _uri(String ruta, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$ruta');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Future<List<Producto>> productos({String q = '', String? categoria}) async {
    final query = <String, String>{};
    if (q.trim().isNotEmpty) query['q'] = q.trim();
    if (categoria != null && categoria.isNotEmpty) {
      query['categoria'] = categoria;
    }
    final datos = await _enviar(
      () => _cliente.get(_uri('/cadena/api/productos/', query)),
    );
    final lista = datos['productos'] as List<dynamic>;
    return lista
        .map((e) => Producto.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Producto> producto(int id) async {
    final datos = await _enviar(
      () => _cliente.get(_uri('/cadena/api/productos/$id/')),
    );
    return Producto.fromJson(datos);
  }

  /// POST con el carrito [{id, cantidad}] y los datos de entrega.
  Future<Recomendacion> recomendar({
    required Map<int, int> carrito,
    required DatosEntrega entrega,
  }) async {
    final cuerpo = {
      ...entrega.toJson(),
      'productos': [
        for (final linea in carrito.entries)
          {'id': linea.key, 'cantidad': linea.value},
      ],
    };
    final datos = await _enviar(
      () => _cliente.post(
        _uri('/cadena/api/recomendar/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(cuerpo),
      ),
      espera: timeoutRecomendar,
    );
    return Recomendacion.fromJson(datos);
  }

  Future<Recomendacion> pedido(String folio) async {
    final limpio = folio.trim().toUpperCase();
    if (limpio.isEmpty) {
      throw const ApiException('Escribe un folio.');
    }
    final datos = await _enviar(
      () => _cliente.get(_uri('/cadena/api/pedidos/$limpio/')),
    );
    return Recomendacion.fromJson(datos);
  }

  /// Manda el mensaje del comprador al asistente. El modelo vive en el
  /// servidor; la app solo recibe la intención y la respuesta.
  Future<RespuestaAsistente> preguntar(String mensaje) async {
    final texto = mensaje.trim();
    if (texto.isEmpty) {
      throw const ApiException('Escribe una pregunta.');
    }
    final datos = await _enviar(
      () => _cliente.post(
        _uri('/cadena/api/asistente/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'mensaje': texto}),
      ),
    );
    return RespuestaAsistente.fromJson(datos);
  }

  /// Hace la petición con timeout y traduce cualquier falla a ApiException.
  Future<Map<String, dynamic>> _enviar(
    Future<http.Response> Function() peticion, {
    Duration espera = timeout,
  }) async {
    final http.Response respuesta;
    try {
      respuesta = await peticion().timeout(espera);
    } on TimeoutException {
      throw ApiException(
        'El servidor no respondió en ${espera.inSeconds} s. '
        'Revisa que Django esté corriendo en $baseUrl.',
      );
    } on SocketException {
      throw ApiException(
        'No se pudo conectar con $baseUrl. ¿Corre '
        '"python manage.py runserver 0.0.0.0:8000"? Cambia la URL en Ajustes.',
      );
    } on http.ClientException catch (e) {
      throw ApiException('Error de red: ${e.message}');
    }

    Map<String, dynamic> cuerpo;
    try {
      cuerpo =
          jsonDecode(utf8.decode(respuesta.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw ApiException(
        'El servidor respondió algo que no es JSON (${respuesta.statusCode}).',
        status: respuesta.statusCode,
      );
    }

    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      return cuerpo;
    }

    // 400, 404 y 503 traen {"error": "..."} desde el backend.
    var mensaje =
        (cuerpo['error'] ?? 'Error ${respuesta.statusCode}') as String;
    final campos = cuerpo['campos'];
    if (campos is List && campos.isNotEmpty) {
      mensaje = '$mensaje: ${campos.join(', ')}';
    }
    throw ApiException(mensaje, status: respuesta.statusCode);
  }
}
