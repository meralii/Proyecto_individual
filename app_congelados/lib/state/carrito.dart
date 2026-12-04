import 'package:flutter/foundation.dart';

import '../models/producto.dart';

/// Carrito compartido entre pantallas (Provider + ChangeNotifier).
///
/// Solo guarda qué productos y cuántos; el peso, volumen y temperatura los
/// calcula el backend al recomendar.
class Carrito extends ChangeNotifier {
  final Map<int, Producto> _productos = {};
  final Map<int, int> _cantidades = {};

  List<Producto> get productos => _productos.values.toList();

  /// {id: cantidad} tal como lo espera la API.
  Map<int, int> get cantidades => Map.unmodifiable(_cantidades);

  int cantidadDe(int id) => _cantidades[id] ?? 0;

  int get totalArticulos =>
      _cantidades.values.fold(0, (suma, cantidad) => suma + cantidad);

  double get totalMxn => _productos.values.fold(
    0,
    (suma, p) => suma + p.precioMxn * cantidadDe(p.id),
  );

  bool get vacio => _cantidades.isEmpty;

  void agregar(Producto producto, [int cantidad = 1]) {
    _productos[producto.id] = producto;
    _cantidades[producto.id] = cantidadDe(producto.id) + cantidad;
    notifyListeners();
  }

  void cambiarCantidad(int id, int cantidad) {
    if (cantidad <= 0) {
      quitar(id);
      return;
    }
    _cantidades[id] = cantidad;
    notifyListeners();
  }

  void quitar(int id) {
    _productos.remove(id);
    _cantidades.remove(id);
    notifyListeners();
  }

  void vaciar() {
    _productos.clear();
    _cantidades.clear();
    notifyListeners();
  }
}
