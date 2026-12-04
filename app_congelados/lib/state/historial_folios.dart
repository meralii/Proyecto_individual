import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/recomendacion.dart';

const String _claveHistorial = 'historial_folios';

/// Un pedido recordado en este dispositivo: lo suficiente para reconocerlo
/// en la lista. El detalle completo se vuelve a pedir al backend con el folio.
class FolioGuardado {
  const FolioGuardado({
    required this.folio,
    required this.cadena,
    required this.slot,
    required this.resumen,
    required this.fecha,
  });

  final String folio;
  final String cadena;
  final String slot;

  /// «2 × Helado de vainilla 1 L, 1 × Leche entera…».
  final String resumen;
  final DateTime fecha;

  factory FolioGuardado.desdeRecomendacion(Recomendacion r) {
    return FolioGuardado(
      folio: r.folio,
      cadena: r.cadena,
      slot: r.plan.slot.texto,
      resumen: r.productos.map((p) => '${p.cantidad} × ${p.nombre}').join(', '),
      fecha: (r.creado ?? DateTime.now()).toLocal(),
    );
  }

  factory FolioGuardado.fromJson(Map<String, dynamic> json) => FolioGuardado(
    folio: json['folio'] as String,
    cadena: (json['cadena'] ?? '') as String,
    slot: (json['slot'] ?? '') as String,
    resumen: (json['resumen'] ?? '') as String,
    fecha: DateTime.tryParse(json['fecha'] as String? ?? '') ?? DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'folio': folio,
    'cadena': cadena,
    'slot': slot,
    'resumen': resumen,
    'fecha': fecha.toIso8601String(),
  };
}

/// Historial de folios de ESTE dispositivo (no hay cuentas de usuario, así
/// que el backend no sabe qué pedidos son de quién). Se guarda con
/// shared_preferences, igual que la URL del servidor en `config.dart`.
class HistorialFolios extends ChangeNotifier {
  HistorialFolios([List<FolioGuardado>? folios]) : _folios = folios ?? [];

  static const int maximo = 50;

  final List<FolioGuardado> _folios;

  /// Del más reciente al más antiguo.
  List<FolioGuardado> get folios => List.unmodifiable(_folios);
  bool get vacio => _folios.isEmpty;

  static Future<HistorialFolios> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(_claveHistorial);
      if (texto == null) return HistorialFolios();
      final lista = (jsonDecode(texto) as List<dynamic>)
          .map((e) => FolioGuardado.fromJson(e as Map<String, dynamic>))
          .toList();
      return HistorialFolios(lista);
    } catch (_) {
      // Datos corruptos o almacenamiento no disponible: se empieza vacío.
      return HistorialFolios();
    }
  }

  /// Agrega (o sube al principio) el pedido. Se llama al recomendar y al
  /// consultar un folio que sí existe.
  Future<void> recordar(Recomendacion r) async {
    _folios.removeWhere((f) => f.folio == r.folio);
    _folios.insert(0, FolioGuardado.desdeRecomendacion(r));
    if (_folios.length > maximo) _folios.removeRange(maximo, _folios.length);
    notifyListeners();
    await _guardar();
  }

  Future<void> quitar(String folio) async {
    _folios.removeWhere((f) => f.folio == folio);
    notifyListeners();
    await _guardar();
  }

  Future<void> borrarTodo() async {
    _folios.clear();
    notifyListeners();
    await _guardar();
  }

  Future<void> _guardar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _claveHistorial,
        jsonEncode(_folios.map((f) => f.toJson()).toList()),
      );
    } catch (_) {
      // Si no se puede escribir, el historial sigue en memoria esta sesión.
    }
  }
}
