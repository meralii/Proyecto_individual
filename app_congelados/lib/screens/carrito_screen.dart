import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/producto.dart';
import '../state/carrito.dart';
import '../tema.dart';
import '../widgets/tarjeta_producto.dart';
import 'datos_entrega_screen.dart';

/// Carrito: cambiar cantidades, quitar productos y continuar a la entrega.
/// Diseño de súper en línea: lista de artículos a la izquierda y resumen
/// con el botón "Continuar" a la derecha (abajo en pantallas angostas).
class CarritoScreen extends StatelessWidget {
  const CarritoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<Carrito>();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Carrito'),
        actions: [
          if (!carrito.vacio)
            IconButton(
              tooltip: 'Vaciar',
              icon: const Icon(Icons.delete_sweep),
              onPressed: carrito.vaciar,
            ),
        ],
      ),
      body: carrito.vacio
          ? const _CarritoVacio()
          : LayoutBuilder(
              builder: (context, medidas) {
                final ancho = medidas.maxWidth >= 900;
                final lista = _ListaArticulos(carrito: carrito);
                final resumen = _Resumen(carrito: carrito);
                if (ancho) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1400),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: lista),
                              const SizedBox(width: 36),
                              SizedBox(width: 480, child: resumen),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(12),
                  children: [lista, const SizedBox(height: 16), resumen],
                );
              },
            ),
    );
  }
}

class _CarritoVacio extends StatelessWidget {
  const _CarritoVacio();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.shopping_cart_outlined,
              size: 72,
              color: Colores.textoSuave,
            ),
            SizedBox(height: 12),
            Text(
              'El carrito está vacío. Agrega productos desde el catálogo.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colores.texto),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloque blanco con el título "n artículos" y un renglón por producto.
class _ListaArticulos extends StatelessWidget {
  const _ListaArticulos({required this.carrito});

  final Carrito carrito;

  @override
  Widget build(BuildContext context) {
    final productos = carrito.productos.toList();
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colores.borde),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${carrito.totalArticulos} artículos',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colores.texto,
                  ),
                ),
              ),
              const Icon(Icons.keyboard_arrow_up, color: Colores.texto),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < productos.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Colores.borde),
            _RenglonArticulo(producto: productos[i], carrito: carrito),
          ],
        ],
      ),
    );
  }
}

/// Un artículo: etiquetas, foto, precio, nombre y la fila de acciones
/// ("Eliminar" y el selector de cantidad en píldora).
class _RenglonArticulo extends StatelessWidget {
  const _RenglonArticulo({required this.producto, required this.carrito});

  final Producto producto;
  final Carrito carrito;

  @override
  Widget build(BuildContext context) {
    final p = producto;
    final cantidad = carrito.cantidadDe(p.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _Insignia(
                p.congelado ? 'Congelado' : 'Refrigerado',
                contorno: true,
              ),
              if (p.contieneHelado) const _Insignia('Con helado'),
              _Insignia(p.categoriaNombre),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: ImagenProducto(
                  categoria: p.categoria,
                  productoId: p.id,
                  tamanoIcono: 56,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: PrecioTienda(p.precioMxn * cantidad, tamano: 28),
                    ),
                    if (cantidad > 1)
                      Text(
                        '\$${p.precioMxn.toStringAsFixed(2)} c/u',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colores.textoSuave,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      p.nombre,
                      style: const TextStyle(
                        fontSize: 18,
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
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Icon(Icons.ac_unit, size: 20, color: Colores.texto),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Viaja en cadena de frío',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colores.texto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 24,
              runSpacing: 8,
              children: [
                _Enlace(
                  'Eliminar',
                  onTap: () => carrito.cambiarCantidad(p.id, 0),
                ),
                _SelectorCantidad(
                  cantidad: cantidad,
                  onMenos: () => carrito.cambiarCantidad(p.id, cantidad - 1),
                  onMas: () => carrito.cambiarCantidad(p.id, cantidad + 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta pequeña: azul con contorno o en fondo azul claro.
class _Insignia extends StatelessWidget {
  const _Insignia(this.texto, {this.contorno = false});

  final String texto;
  final bool contorno;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: contorno ? Colors.white : const Color(0xFFE6F1FC),
        border: Border.all(color: contorno ? Colores.azul : Colors.transparent),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Colores.azulOscuro,
        ),
      ),
    );
  }
}

/// Texto subrayado que funciona como botón ("Eliminar", "Elegir"…).
class _Enlace extends StatelessWidget {
  const _Enlace(this.texto, {required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          texto,
          style: const TextStyle(
            fontSize: 16,
            color: Colores.texto,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}

/// Píldora con contorno: "−  n  +".
class _SelectorCantidad extends StatelessWidget {
  const _SelectorCantidad({
    required this.cantidad,
    required this.onMenos,
    required this.onMas,
  });

  final int cantidad;
  final VoidCallback onMenos;
  final VoidCallback onMas;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(
        border: Border.all(color: Colores.textoSuave),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Quitar uno',
            icon: const Icon(Icons.remove, color: Colores.texto),
            onPressed: onMenos,
          ),
          SizedBox(
            width: 44,
            child: Text(
              '$cantidad',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colores.texto,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Agregar uno',
            icon: const Icon(Icons.add, color: Colores.texto),
            onPressed: onMas,
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de resumen: botón "Continuar", subtotal y total estimado.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.carrito});

  final Carrito carrito;

  @override
  Widget build(BuildContext context) {
    final total = '\$${carrito.totalMxn.toStringAsFixed(2)}';
    const fuerte = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: Colores.texto,
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colores.borde),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                textStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DatosEntregaScreen()),
              ),
              child: const Text('Continuar'),
            ),
          ),
          const Divider(height: 1, color: Colores.borde),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Subtotal ', style: fuerte),
                            TextSpan(
                              text: '(${carrito.totalArticulos} artículos)',
                              style: const TextStyle(
                                fontSize: 17,
                                color: Colores.texto,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(total, style: const TextStyle(fontSize: 17)),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(height: 1, color: Colores.borde),
                const SizedBox(height: 16),
                const Text(
                  'La cadena de frío y el horario de entrega se eligen en '
                  'el siguiente paso.',
                  style: TextStyle(fontSize: 14, color: Colores.textoSuave),
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total estimado',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colores.texto,
                        ),
                      ),
                    ),
                    Text(
                      total,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colores.texto,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Los precios incluyen IVA',
                  style: TextStyle(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: Colores.textoSuave,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
