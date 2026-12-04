import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/producto.dart';
import '../services/api_service.dart';
import '../state/carrito.dart';
import '../widgets/estado_vista.dart';
import '../tema.dart';
import '../widgets/tarjeta_producto.dart';

/// Detalle de un producto (`GET /cadena/api/productos/<id>/`) y botón para
/// agregarlo al carrito con cantidad.
class DetalleProductoScreen extends StatefulWidget {
  const DetalleProductoScreen({super.key, required this.productoId});

  final int productoId;

  @override
  State<DetalleProductoScreen> createState() => _DetalleProductoScreenState();
}

class _DetalleProductoScreenState extends State<DetalleProductoScreen> {
  late Future<Producto> _producto;
  int _cantidad = 1;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  void _cargar() {
    setState(() {
      _producto = context.read<ApiService>().producto(widget.productoId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle')),
      body: FutureBuilder<Producto>(
        future: _producto,
        builder: (context, estado) {
          if (estado.connectionState != ConnectionState.done) {
            return const VistaCargando();
          }
          if (estado.hasError) {
            return VistaError(
              mensaje: estado.error.toString(),
              onReintentar: _cargar,
            );
          }
          return _detalle(estado.data!);
        },
      ),
    );
  }

  /// En pantallas anchas: imagen a la izquierda e información a la derecha.
  /// En angostas (celular): imagen arriba e información abajo.
  Widget _detalle(Producto p) {
    return LayoutBuilder(
      builder: (context, medidas) {
        final imagen = AspectRatio(
          aspectRatio: 1,
          child: ImagenProducto(
            categoria: p.categoria,
            productoId: p.id,
            tamanoIcono: 120,
          ),
        );
        if (medidas.maxWidth >= 800) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: imagen,
                      ),
                    ),
                    const SizedBox(width: 32),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _informacion(p),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: imagen,
              ),
            ),
            const SizedBox(height: 16),
            ..._informacion(p),
          ],
        );
      },
    );
  }

  /// Categoría, nombre, precio, ficha y el botón para agregar al carrito.
  List<Widget> _informacion(Producto p) {
    final tema = Theme.of(context);
    return [
      Text(
        p.categoriaNombre,
        style: const TextStyle(
          color: Colores.azul,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        p.nombre,
        style: tema.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      PrecioTienda(p.precioMxn, tamano: 32),
      const SizedBox(height: 12),
      Text(p.descripcion),
      const SizedBox(height: 16),
      Card(
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.attach_money),
              title: Text('\$${p.precioMxn.toStringAsFixed(2)} MXN'),
            ),
            ListTile(
              leading: const Icon(Icons.thermostat),
              title: EtiquetaTemperatura(p.tempRequeridaC),
              subtitle: Text(p.congelado ? 'Congelado' : 'Refrigerado'),
            ),
            ListTile(
              leading: const Icon(Icons.scale),
              title: Text('${p.pesoKg} kg · ${p.volumenL} L'),
            ),
            if (p.contieneHelado)
              const ListTile(
                leading: Icon(Icons.icecream),
                title: Text('Contiene helado'),
                subtitle: Text('Con calor solo viaja en hielo seco o camión'),
              ),
            ListTile(
              leading: const Icon(Icons.inventory),
              title: Text('Stock: ${p.stock}'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton.outlined(
            onPressed: _cantidad > 1 ? () => setState(() => _cantidad--) : null,
            icon: const Icon(Icons.remove),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text('$_cantidad', style: tema.textTheme.headlineSmall),
          ),
          IconButton.outlined(
            onPressed: () => setState(() => _cantidad++),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () {
          context.read<Carrito>().agregar(p, _cantidad);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$_cantidad × ${p.nombre} al carrito')),
          );
          Navigator.pop(context);
        },
        icon: const Icon(Icons.add_shopping_cart),
        label: const Text('Agregar al carrito'),
      ),
    ];
  }
}
