import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/api_service.dart';
import '../state/carrito.dart';
import '../state/historial_folios.dart';
import '../tema.dart';
import '../widgets/estado_vista.dart';
import '../widgets/tarjeta_producto.dart';
import 'resultado_screen.dart';

/// Paso final del pedido (checkout). El comprador escribe su dirección y el
/// tráfico; el backend calcula la distancia desde la tienda, la temperatura de
/// hoy en el destino, la hora de salida (ahora) y la zona. Los campos del
/// producto (peso, volumen, temperatura, categoría, helado…) los calcula a
/// partir del carrito.
///
/// Diseño: a la izquierda la forma de entrega con los productos; a la derecha
/// el resumen de compra con el botón para recomendar la cadena de frío.
class DatosEntregaScreen extends StatefulWidget {
  const DatosEntregaScreen({super.key});

  @override
  State<DatosEntregaScreen> createState() => _DatosEntregaScreenState();
}

class _DatosEntregaScreenState extends State<DatosEntregaScreen> {
  final _form = GlobalKey<FormState>();
  final _direccion = TextEditingController();
  String _trafico = 'medio';

  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _recomendar() async {
    if (!_form.currentState!.validate()) return;
    final carrito = context.read<Carrito>();
    final api = context.read<ApiService>();
    final historial = context.read<HistorialFolios>();
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final resultado = await api.recomendar(
        carrito: carrito.cantidades,
        entrega: DatosEntrega(direccion: _direccion.text, trafico: _trafico),
      );
      // El folio queda guardado en el dispositivo para no perderlo.
      historial.recordar(resultado);
      if (!mounted) return;
      carrito.vaciar();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ResultadoScreen(recomendacion: resultado),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.mensaje;
        _enviando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<Carrito>();
    final entrega = _FormaEntrega(
      direccion: _direccion,
      trafico: _trafico,
      alCambiarTrafico: (v) => setState(() => _trafico = v),
      carrito: carrito,
    );
    final resumen = _ResumenCompra(
      carrito: carrito,
      enviando: _enviando,
      error: _error,
      onRecomendar: _enviando || carrito.vacio ? null : _recomendar,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Finalizar pedido')),
      body: AbsorbPointer(
        absorbing: _enviando,
        child: Form(
          key: _form,
          child: LayoutBuilder(
            builder: (context, medidas) {
              if (medidas.maxWidth >= 900) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(40, 28, 40, 40),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1000),
                            child: entrega,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 460,
                      color: Colores.fondo,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(28, 28, 28, 40),
                        child: resumen,
                      ),
                    ),
                  ],
                );
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [entrega, const SizedBox(height: 24), resumen],
              );
            },
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ forma de entrega

class _FormaEntrega extends StatelessWidget {
  const _FormaEntrega({
    required this.direccion,
    required this.trafico,
    required this.alCambiarTrafico,
    required this.carrito,
  });

  final TextEditingController direccion;
  final String trafico;
  final ValueChanged<String> alCambiarTrafico;
  final Carrito carrito;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _TituloGrande('Forma de entrega'),
        const SizedBox(height: 16),
        _TarjetaRedondeada(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EncabezadoEnvio(direccion: direccion),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Envío en cadena de frío',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colores.texto,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text.rich(
                      TextSpan(
                        style: TextStyle(fontSize: 17, color: Colores.texto),
                        children: [
                          TextSpan(text: 'Fecha y hora de entrega  '),
                          TextSpan(
                            text: 'Hoy, ventana de 2 h',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'La hora exacta se calcula con la distancia y el tráfico '
                      'al recomendar la cadena de frío.',
                      style: TextStyle(fontSize: 13, color: Colores.textoSuave),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Tráfico en tu zona',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colores.texto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'bajo', label: Text('Bajo')),
                        ButtonSegment(value: 'medio', label: Text('Medio')),
                        ButtonSegment(value: 'alto', label: Text('Alto')),
                      ],
                      selected: {trafico},
                      onSelectionChanged: (s) => alCambiarTrafico(s.first),
                    ),
                    const SizedBox(height: 24),
                    const Divider(height: 1, color: Colores.borde),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tus productos (${carrito.totalArticulos})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colores.texto,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Ver detalle'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final p in carrito.productos)
                          _MiniaturaProducto(
                            categoria: p.categoria,
                            productoId: p.id,
                            nombre: p.nombre,
                            cantidad: carrito.cantidadDe(p.id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Franja de color con el tipo de envío, la dirección y la tienda de salida.
class _EncabezadoEnvio extends StatelessWidget {
  const _EncabezadoEnvio({required this.direccion});

  final TextEditingController direccion;

  @override
  Widget build(BuildContext context) {
    final campo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Envío a:',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Colores.texto,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: direccion,
          keyboardType: TextInputType.streetAddress,
          textCapitalization: TextCapitalization.sentences,
          minLines: 1,
          maxLines: 3,
          style: const TextStyle(fontSize: 16),
          decoration: const InputDecoration(
            hintText: 'Calle y número, colonia, ciudad, CP',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
          validator: (texto) {
            final limpio = (texto ?? '').trim();
            if (limpio.length < 10) {
              return 'Escribe calle, número, colonia y ciudad';
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        const Text(
          'Con tu dirección calculamos la distancia desde la tienda y la '
          'temperatura de hoy en tu zona.',
          style: TextStyle(fontSize: 12.5, color: Colores.textoSuave),
        ),
      ],
    );

    return Container(
      color: const Color(0xFFFFF7DD),
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, medidas) {
          if (medidas.maxWidth >= 720) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 22),
                  child: _InsigniaEnvio(),
                ),
                const SizedBox(width: 28),
                Expanded(child: campo),
                const SizedBox(width: 28),
                const SizedBox(
                  width: 220,
                  child: Padding(
                    padding: EdgeInsets.only(top: 30),
                    child: _TiendaSalida(),
                  ),
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _InsigniaEnvio(),
              const SizedBox(height: 16),
              campo,
              const SizedBox(height: 16),
              const _TiendaSalida(),
            ],
          );
        },
      ),
    );
  }
}

class _InsigniaEnvio extends StatelessWidget {
  const _InsigniaEnvio();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.local_shipping_outlined, size: 40, color: Colores.azul),
        SizedBox(height: 4),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colores.azul,
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text(
              'Envío a domicilio',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TiendaSalida extends StatelessWidget {
  const _TiendaSalida();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tu pedido será surtido por la tienda:',
          style: TextStyle(fontSize: 12.5, color: Colores.texto),
        ),
        SizedBox(height: 4),
        Row(
          children: [
            Icon(Icons.storefront_outlined, size: 20, color: Colores.texto),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Súper Congelados',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Colores.texto,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniaturaProducto extends StatelessWidget {
  const _MiniaturaProducto({
    required this.categoria,
    required this.productoId,
    required this.nombre,
    required this.cantidad,
  });

  final String categoria;
  final int productoId;
  final String nombre;
  final int cantidad;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '$cantidad × $nombre',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colores.borde),
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.all(4),
            child: ImagenProducto(
              categoria: categoria,
              productoId: productoId,
              tamanoIcono: 40,
            ),
          ),
          if (cantidad > 1)
            Positioned(
              top: -6,
              right: -6,
              child: CircleAvatar(
                radius: 12,
                backgroundColor: Colores.amarillo,
                child: Text(
                  '$cantidad',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colores.texto,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ resumen

class _ResumenCompra extends StatelessWidget {
  const _ResumenCompra({
    required this.carrito,
    required this.enviando,
    required this.error,
    required this.onRecomendar,
  });

  final Carrito carrito;
  final bool enviando;
  final String? error;
  final VoidCallback? onRecomendar;

  @override
  Widget build(BuildContext context) {
    final subtotal = '\$${carrito.totalMxn.toStringAsFixed(2)}';
    final articulos = carrito.totalArticulos;
    const normal = TextStyle(fontSize: 16, color: Colores.texto);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TituloGrande('Resumen de compra'),
        const SizedBox(height: 16),
        _TarjetaRedondeada(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Renglon(
                  izquierda: Text.rich(
                    TextSpan(
                      style: normal,
                      children: [
                        const TextSpan(
                          text: 'Subtotal  ',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text:
                              '($articulos ${articulos == 1 ? 'artículo' : 'artículos'})',
                        ),
                      ],
                    ),
                  ),
                  derecha: Text(
                    subtotal,
                    style: normal.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
                const _Renglon(
                  izquierda: Text('Envío', style: normal),
                  derecha: Text(
                    'Al recomendar',
                    style: TextStyle(fontSize: 15, color: Colores.textoSuave),
                  ),
                ),
                const SizedBox(height: 10),
                const _Renglon(
                  izquierda: Text(
                    'Cadena de frío',
                    style: TextStyle(fontSize: 16, color: Colores.azul),
                  ),
                  derecha: Text(
                    'La elige el modelo',
                    style: TextStyle(fontSize: 15, color: Colores.azul),
                  ),
                ),
                const SizedBox(height: 22),
                _Renglon(
                  izquierda: const Text(
                    'Total estimado',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colores.texto,
                    ),
                  ),
                  derecha: Text(
                    subtotal,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colores.texto,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '* Incluye IVA. El costo de la cadena de frío se suma al '
                    'recomendar.',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 12.5, color: Colores.textoSuave),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (error != null) ...[BandaError(error!), const SizedBox(height: 16)],
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed: onRecomendar,
          icon: enviando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.ac_unit),
          label: Text(
            enviando
                ? 'Ubicando la dirección y consultando al modelo…'
                : 'Recomendar cadena de frío',
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: Colores.azul,
            side: const BorderSide(color: Colores.azul, width: 1.5),
          ),
          onPressed: enviando ? null : () => Navigator.pop(context),
          child: const Text('Regresar al carrito'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ piezas comunes

class _TituloGrande extends StatelessWidget {
  const _TituloGrande(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      style: const TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w600,
        color: Colores.texto,
      ),
    );
  }
}

class _TarjetaRedondeada extends StatelessWidget {
  const _TarjetaRedondeada({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colores.borde),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Renglon extends StatelessWidget {
  const _Renglon({required this.izquierda, required this.derecha});

  final Widget izquierda;
  final Widget derecha;

  @override
  Widget build(BuildContext context) {
    // El lado derecho también se puede partir en dos líneas: en celular
    // "La elige el modelo" no cabe junto a la etiqueta.
    return Row(
      children: [
        Expanded(child: izquierda),
        const SizedBox(width: 12),
        Flexible(
          child: Align(alignment: Alignment.centerRight, child: derecha),
        ),
      ],
    );
  }
}
