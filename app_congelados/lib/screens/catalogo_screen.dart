import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../tema.dart';
import '../models/producto.dart';
import '../services/api_service.dart';
import '../state/carrito.dart';
import '../widgets/encabezado_tienda.dart';
import '../widgets/estado_vista.dart';
import '../widgets/tarjeta_producto.dart';
import 'detalle_producto_screen.dart';

/// Catálogo con búsqueda y filtro por categoría.
class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  final _buscador = TextEditingController();
  Timer? _espera;
  String? _categoria;

  bool _cargando = true;
  String? _error;
  List<Producto> _productos = const [];
  ApiService? _apiUsada;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Se vuelve a cargar si cambia la URL del servidor en Ajustes.
    final api = context.watch<ApiService>();
    if (!identical(api, _apiUsada)) {
      _apiUsada = api;
      _cargar();
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _buscador.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final productos = await _apiUsada!.productos(
        q: _buscador.text,
        categoria: _categoria,
      );
      if (!mounted) return;
      setState(() {
        _productos = productos;
        _cargando = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _cargando = false;
      });
    }
  }

  void _alEscribir(String _) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 400), _cargar);
  }

  void _agregar(Producto producto) {
    context.read<Carrito>().agregar(producto);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${producto.nombre} agregado al carrito'),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  // Mismo filtro que antes: guarda la categoría y vuelve a pedir el catálogo.
  void _seleccionarCategoria(String? clave) {
    setState(() => _categoria = clave);
    _cargar();
  }

  void _limpiarBusqueda() {
    _buscador.clear();
    _cargar();
  }

  static final Map<String?, String> _opciones = {null: 'Todo', ...categorias};

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<Carrito>();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'asistente',
        onPressed: () => Navigator.pushNamed(context, Rutas.asistente),
        backgroundColor: Colores.amarillo,
        foregroundColor: Colores.azulOscuro,
        icon: const Icon(Icons.support_agent),
        label: const Text('Asistente'),
      ),
      body: Column(
        children: [
          EncabezadoTienda(
            buscador: _buscador,
            onCambio: _alEscribir,
            onBuscar: _cargar,
            onLimpiar: _limpiarBusqueda,
          ),
          BarraMenu(
            opciones: _opciones,
            seleccionada: _categoria,
            onSeleccionar: _seleccionarCategoria,
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, medidas) {
                final conPanel = medidas.maxWidth >= 1000;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (conPanel)
                      PanelFiltros(
                        opciones: _opciones,
                        seleccionada: _categoria,
                        onSeleccionar: _seleccionarCategoria,
                      ),
                    Expanded(
                      child: ColoredBox(
                        color: Colors.white,
                        child: _contenido(carrito),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _contenido(Carrito carrito) {
    if (_cargando) return const VistaCargando(mensaje: 'Cargando catálogo…');
    if (_error != null) {
      return VistaError(mensaje: _error!, onReintentar: _cargar);
    }
    if (_productos.isEmpty) {
      return const Center(child: Text('No hay productos con ese filtro.'));
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            sliver: SliverToBoxAdapter(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: _opciones[_categoria] == 'Todo'
                          ? 'Resultados '
                          : '${_opciones[_categoria]} ',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colores.texto,
                      ),
                    ),
                    TextSpan(
                      text: '(${_productos.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colores.textoSuave,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            sliver: SliverLayoutBuilder(
              builder: (context, medidas) {
                // Columnas de máximo 280 px; la altura sigue al ancho porque
                // la imagen es cuadrada (+ ~215 px de precio y textos).
                final columnas = (medidas.crossAxisExtent / 280).ceil().clamp(
                  2,
                  6,
                );
                final anchoColumna =
                    (medidas.crossAxisExtent - 8 * (columnas - 1)) / columnas;
                return SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columnas,
                    mainAxisExtent: anchoColumna + 215,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 12,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    childCount: _productos.length,
                    (context, i) {
                      final producto = _productos[i];
                      return TarjetaProducto(
                        producto: producto,
                        cantidadEnCarrito: carrito.cantidadDe(producto.id),
                        onAgregar: () => _agregar(producto),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DetalleProductoScreen(productoId: producto.id),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
