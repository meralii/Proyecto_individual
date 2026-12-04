/// Producto del catálogo (GET /cadena/api/productos/).
class Producto {
  const Producto({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.categoriaNombre,
    required this.tempRequeridaC,
    required this.pesoKg,
    required this.volumenL,
    required this.precioMxn,
    required this.contieneHelado,
    required this.stock,
    required this.descripcion,
  });

  final int id;
  final String nombre;
  final String categoria;
  final String categoriaNombre;
  final double tempRequeridaC;
  final double pesoKg;
  final double volumenL;
  final double precioMxn;
  final bool contieneHelado;
  final int stock;
  final String descripcion;

  bool get congelado => tempRequeridaC <= -15;

  factory Producto.fromJson(Map<String, dynamic> json) {
    return Producto(
      id: (json['id'] as num).toInt(),
      nombre: json['nombre'] as String,
      categoria: json['categoria'] as String,
      categoriaNombre:
          (json['categoria_nombre'] ?? json['categoria']) as String,
      tempRequeridaC: (json['temp_requerida_c'] as num).toDouble(),
      pesoKg: (json['peso_kg'] as num).toDouble(),
      volumenL: (json['volumen_l'] as num).toDouble(),
      precioMxn: (json['precio_mxn'] as num).toDouble(),
      contieneHelado: json['contiene_helado'] == true,
      stock: (json['stock'] as num? ?? 0).toInt(),
      descripcion: (json['descripcion'] ?? '') as String,
    );
  }
}

/// Categorías del catálogo (mismos valores que el backend).
const Map<String, String> categorias = {
  'helado': 'Helado',
  'carnes': 'Carnes',
  'mariscos': 'Mariscos',
  'lacteos': 'Lácteos',
  'verduras_congeladas': 'Verduras congeladas',
  'comida_preparada': 'Comida preparada',
};
