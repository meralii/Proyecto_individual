import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/producto.dart';
import '../tema.dart';

const Map<String, IconData> iconosCategoria = {
  'helado': Icons.icecream_outlined,
  'carnes': Icons.kebab_dining_outlined,
  'mariscos': Icons.set_meal_outlined,
  'lacteos': Icons.local_drink_outlined,
  'verduras_congeladas': Icons.eco_outlined,
  'comida_preparada': Icons.lunch_dining_outlined,
};

/// Color de fondo de la "foto" de cada categoría.
const Map<String, Color> coloresCategoria = {
  'helado': Color(0xFFFCE4EC),
  'carnes': Color(0xFFFBE9E7),
  'mariscos': Color(0xFFE3F2FD),
  'lacteos': Color(0xFFF1F8E9),
  'verduras_congeladas': Color(0xFFE8F5E9),
  'comida_preparada': Color(0xFFFFF8E1),
};

/// Temperatura con color: azul si es congelado, verde si es refrigerado.
class EtiquetaTemperatura extends StatelessWidget {
  const EtiquetaTemperatura(this.grados, {super.key});

  final double grados;

  @override
  Widget build(BuildContext context) {
    final congelado = grados <= -15;
    final color = congelado ? Colores.azulOscuro : Colores.verde;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.thermostat, size: 16, color: color),
        Text(
          '${grados.toStringAsFixed(0)} °C',
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Precio estilo tienda: "$139" grande y los centavos en superíndice.
class PrecioTienda extends StatelessWidget {
  const PrecioTienda(
    this.precio, {
    super.key,
    this.tamano = 22,
    this.color = Colores.texto,
  });

  final double precio;
  final double tamano;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final texto = precio.toStringAsFixed(2);
    final partes = texto.split('.');
    final chico = TextStyle(
      fontSize: tamano * 0.55,
      fontWeight: FontWeight.w800,
      color: color,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: tamano * 0.12),
          child: Text('\$', style: chico),
        ),
        Text(
          partes[0],
          style: TextStyle(
            fontSize: tamano,
            fontWeight: FontWeight.w800,
            color: color,
            height: 1.1,
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: tamano * 0.12),
          child: Text(partes[1], style: chico),
        ),
      ],
    );
  }
}

/// Etiqueta rectangular de la esquina ("Destacado", "Rebaja"…).
class EtiquetaEsquina extends StatelessWidget {
  const EtiquetaEsquina(
    this.texto, {
    super.key,
    required this.color,
    this.icono,
  });

  final String texto;
  final Color color;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 14, color: Colors.white),
            const SizedBox(width: 3),
          ],
          Text(
            texto,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Fotos disponibles en assets/productos/ (se leen una sola vez del
/// AssetManifest, así no se intenta cargar un archivo que no existe).
class FotosProductos {
  static const carpeta = 'assets/productos/';
  static const extensiones = ['jpg', 'jpeg', 'png', 'webp'];
  static Future<Set<String>>? _disponibles;

  static Future<Set<String>> disponibles() {
    return _disponibles ??= AssetManifest.loadFromAssetBundle(rootBundle)
        .then((manifest) => manifest.listAssets().toSet())
        .catchError((_) => <String>{});
  }

  /// Ruta de la foto del producto, o null si no hay.
  static String? ruta(Set<String> archivos, int id) {
    for (final ext in extensiones) {
      final ruta = '$carpeta$id.$ext';
      if (archivos.contains(ruta)) return ruta;
    }
    return null;
  }
}

/// Foto del producto (`assets/productos/<id>.jpg`). Si no hay foto, muestra el
/// ícono de la categoría sobre un fondo suave.
class ImagenProducto extends StatelessWidget {
  const ImagenProducto({
    super.key,
    required this.categoria,
    this.productoId,
    this.tamanoIcono = 72,
  });

  final String categoria;
  final int? productoId;
  final double tamanoIcono;

  @override
  Widget build(BuildContext context) {
    if (productoId == null) return _icono();
    return FutureBuilder<Set<String>>(
      future: FotosProductos.disponibles(),
      builder: (context, estado) {
        final ruta = estado.hasData
            ? FotosProductos.ruta(estado.data!, productoId!)
            : null;
        if (ruta == null) return _icono();
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.all(4),
          child: Image.asset(
            ruta,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, _, _) => _icono(),
          ),
        );
      },
    );
  }

  Widget _icono() {
    return Container(
      decoration: BoxDecoration(
        color: coloresCategoria[categoria] ?? Colores.fondo,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(
        iconosCategoria[categoria] ?? Icons.kitchen_outlined,
        size: tamanoIcono,
        color: Colores.azulOscuro.withValues(alpha: 0.75),
      ),
    );
  }
}

/// Tarjeta de producto en la cuadrícula del catálogo (estilo súper en línea).
class TarjetaProducto extends StatelessWidget {
  const TarjetaProducto({
    super.key,
    required this.producto,
    this.onTap,
    this.onAgregar,
    this.cantidadEnCarrito = 0,
  });

  final Producto producto;
  final VoidCallback? onTap;
  final VoidCallback? onAgregar;
  final int cantidadEnCarrito;

  @override
  Widget build(BuildContext context) {
    final p = producto;
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 26,
                child: p.contieneHelado
                    ? const EtiquetaEsquina(
                        'Con helado',
                        color: Colores.rojo,
                        icono: Icons.icecream,
                      )
                    : p.congelado
                    ? const EtiquetaEsquina(
                        'Congelado',
                        color: Color(0xFF001E60),
                      )
                    : const EtiquetaEsquina(
                        'Refrigerado',
                        color: Colores.verde,
                      ),
              ),
              const SizedBox(height: 6),
              // Imagen con el botón "+ Agregar" encimado abajo a la izquierda.
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  children: [
                    Positioned.fill(
                      bottom: 18,
                      child: ImagenProducto(
                        categoria: p.categoria,
                        productoId: p.id,
                      ),
                    ),
                    if (onAgregar != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _BotonAgregar(
                              onPressed: onAgregar!,
                              cantidad: cantidadEnCarrito,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: PrecioTienda(p.precioMxn),
              ),
              const SizedBox(height: 4),
              Text(
                p.nombre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  color: Colores.texto,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  EtiquetaTemperatura(p.tempRequeridaC),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '· ${p.pesoKg} kg',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colores.textoSuave,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Envío en cadena de frío',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colores.azul,
                ),
              ),
              Text.rich(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                TextSpan(
                  style: const TextStyle(fontSize: 12, color: Colores.texto),
                  children: [
                    const TextSpan(text: 'Disponibles: '),
                    TextSpan(
                      text: '${p.stock}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BotonAgregar extends StatelessWidget {
  const _BotonAgregar({required this.onPressed, required this.cantidad});

  final VoidCallback onPressed;
  final int cantidad;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        elevation: 2,
        shadowColor: Colors.black38,
      ),
      icon: const Icon(Icons.add, size: 22),
      label: Text(
        cantidad > 0 ? 'Agregar ($cantidad)' : 'Agregar',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }
}
