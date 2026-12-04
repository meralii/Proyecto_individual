import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../models/asistente.dart';
import '../models/producto.dart';
import '../services/api_service.dart';
import '../state/chat.dart';
import '../state/historial_folios.dart';
import '../tema.dart';
import '../widgets/chip_cadena.dart';
import '../widgets/tarjeta_producto.dart';
import 'consulta_folio_screen.dart';
import 'detalle_producto_screen.dart';

/// Chat del comprador (`POST /cadena/api/asistente/`).
///
/// El modelo del asistente vive en Django; aquí solo se manda el texto y se
/// pinta la respuesta. Cuando la respuesta trae una `accion`, se ofrece el
/// botón para abrir la pantalla «normal» (consulta de folio, carrito para
/// recomendar o catálogo): el chat y las pantallas son la misma app.
class AsistenteScreen extends StatefulWidget {
  const AsistenteScreen({super.key});

  @override
  State<AsistenteScreen> createState() => _AsistenteScreenState();
}

class _AsistenteScreenState extends State<AsistenteScreen> {
  final _texto = TextEditingController();
  final _scroll = ScrollController();

  static const _sugerenciasInicio = [
    'Hola',
    '¿Dónde está mi pedido?',
    '¿Por qué me salió hielo seco?',
    '¿Tienen helado?',
    '¿A qué hora entregan?',
    '¿Qué hago si llega derretido?',
  ];

  @override
  void dispose() {
    _texto.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _enviar([String? sugerencia]) async {
    final texto = sugerencia ?? _texto.text;
    if (texto.trim().isEmpty) return;
    _texto.clear();
    final chat = context.read<Chat>();
    final api = context.read<ApiService>();
    final envio = chat.enviar(api, texto);
    _bajar();
    await envio;
    _bajar();
  }

  /// Repite la última pregunta del comprador agregándole el folio elegido
  /// del historial («¿dónde está mi pedido?» → «… 3FA9C21B»).
  void _preguntarConFolio(Chat chat, String folio) {
    final pregunta = chat.mensajes
        .lastWhere(
          (m) => m.rol == Rol.comprador,
          orElse: () => const MensajeChat(
            rol: Rol.comprador,
            texto: 'dónde está mi pedido',
          ),
        )
        .texto;
    _enviar('$pregunta $folio');
  }

  void _bajar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<Chat>();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: Colores.amarillo,
              child: Icon(Icons.ac_unit, size: 18, color: Colores.azulOscuro),
            ),
            SizedBox(width: 10),
            Flexible(child: Text('Asistente', overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          if (!chat.vacio)
            IconButton(
              tooltip: 'Nueva conversación',
              icon: const Icon(Icons.refresh),
              onPressed: chat.enviando ? null : chat.limpiar,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            children: [
              Expanded(
                child: chat.vacio
                    ? _Bienvenida(
                        sugerencias: _sugerenciasInicio,
                        onSugerencia: _enviar,
                      )
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                        itemCount:
                            chat.mensajes.length + (chat.enviando ? 1 : 0),
                        itemBuilder: (context, i) {
                          if (i == chat.mensajes.length) {
                            return const _Escribiendo();
                          }
                          final mensaje = chat.mensajes[i];
                          final ultimo = i == chat.mensajes.length - 1;
                          return _Globo(
                            mensaje: mensaje,
                            onFolio: ultimo && !chat.enviando
                                ? (folio) => _preguntarConFolio(chat, folio)
                                : null,
                            onSugerencia: ultimo && !chat.enviando
                                ? _enviar
                                : null,
                            onReintentar: ultimo && mensaje.error != null
                                ? () => chat.reintentar(
                                    context.read<ApiService>(),
                                  )
                                : null,
                          );
                        },
                      ),
              ),
              _Entrada(
                controlador: _texto,
                enviando: chat.enviando,
                onEnviar: () => _enviar(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bienvenida extends StatelessWidget {
  const _Bienvenida({required this.sugerencias, required this.onSugerencia});

  final List<String> sugerencias;
  final ValueChanged<String> onSugerencia;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        const Center(
          child: CircleAvatar(
            radius: 36,
            backgroundColor: Colores.amarillo,
            child: Icon(
              Icons.support_agent,
              size: 40,
              color: Colores.azulOscuro,
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          '¿En qué te ayudo?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colores.texto,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Pregúntame por tu pedido (con el folio), por qué te salió una '
          'cadena de frío, qué productos tenemos o dudas de la entrega.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: Colores.textoSuave),
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in sugerencias)
              ActionChip(label: Text(s), onPressed: () => onSugerencia(s)),
          ],
        ),
      ],
    );
  }
}

/// Indicador de «escribiendo…» mientras llega la respuesta del servidor.
class _Escribiendo extends StatelessWidget {
  const _Escribiendo();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colores.fondo,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text('Escribiendo…', style: TextStyle(color: Colores.textoSuave)),
          ],
        ),
      ),
    );
  }
}

class _Globo extends StatelessWidget {
  const _Globo({
    required this.mensaje,
    this.onSugerencia,
    this.onReintentar,
    this.onFolio,
  });

  final MensajeChat mensaje;

  /// Solo en el último globo: elegir un folio del historial.
  final ValueChanged<String>? onFolio;
  final ValueChanged<String>? onSugerencia;
  final VoidCallback? onReintentar;

  @override
  Widget build(BuildContext context) {
    final mio = mensaje.rol == Rol.comprador;
    final error = mensaje.error != null;
    final respuesta = mensaje.respuesta;
    final fondo = mio
        ? Colores.azul
        : error
        ? const Color(0xFFFDECEA)
        : Colores.fondo;
    final colorTexto = mio
        ? Colors.white
        : error
        ? Colores.rojo
        : Colores.texto;

    return Align(
      alignment: mio ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.85,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: fondo,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mio ? 16 : 4),
              bottomRight: Radius.circular(mio ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error)
                const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off, size: 16, color: Colores.rojo),
                      SizedBox(width: 6),
                      Text(
                        'Sin respuesta del servidor',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colores.rojo,
                        ),
                      ),
                    ],
                  ),
                ),
              SelectableText(
                mensaje.texto,
                style: TextStyle(fontSize: 15, color: colorTexto, height: 1.35),
              ),
              if (respuesta != null) ..._extras(context, respuesta),
              if (onReintentar != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: onReintentar,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Reintentar'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _extras(BuildContext context, RespuestaAsistente r) {
    return [
      if (r.pedido != null) ...[
        const SizedBox(height: 10),
        _TarjetaPedido(pedido: r.pedido!),
      ],
      if (r.productos.isNotEmpty) ...[
        const SizedBox(height: 10),
        for (final p in r.productos) _FilaProducto(producto: p),
      ],
      if (r.fuentes.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          'Fuente: ${r.fuentes.map((f) => '${f.titulo} › ${f.seccion}').join(' · ')}',
          style: const TextStyle(
            fontSize: 12,
            fontStyle: FontStyle.italic,
            color: Colores.textoSuave,
          ),
        ),
      ],
      // El asistente pidió el folio: se ofrecen los del historial.
      if (onFolio != null && r.accion == 'consultar_folio' && r.folio == null)
        _FoliosDelHistorial(onElegir: onFolio!),
      if (r.accion != null) ...[
        const SizedBox(height: 10),
        _BotonAccion(accion: r.accion!, folio: r.folio),
      ],
      const SizedBox(height: 8),
      // Intención detectada por el modelo (sirve para las capturas y para
      // ver que la respuesta viene del modelo entrenado).
      Text(
        'Intención: ${r.intencion} · ${(r.confianza * 100).toStringAsFixed(0)} %',
        style: const TextStyle(fontSize: 11, color: Colores.textoSuave),
      ),
      if (onSugerencia != null && r.sugerencias.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final s in r.sugerencias)
              ActionChip(
                label: Text(s, style: const TextStyle(fontSize: 13)),
                onPressed: () => onSugerencia!(s),
              ),
          ],
        ),
      ],
    ];
  }
}

class _TarjetaPedido extends StatelessWidget {
  const _TarjetaPedido({required this.pedido});

  final PedidoResumen pedido;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colores.borde),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Folio ${pedido.folio}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          ChipCadena(pedido.cadena),
          if (pedido.slot.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.schedule, size: 16, color: Colores.azulOscuro),
                const SizedBox(width: 6),
                Flexible(child: Text(pedido.slot)),
              ],
            ),
          ],
          if (pedido.corregidoPorReglas) ...[
            const SizedBox(height: 6),
            const Text(
              'Corregido por reglas',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colores.rojo,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilaProducto extends StatelessWidget {
  const _FilaProducto({required this.producto});

  final Producto producto;

  @override
  Widget build(BuildContext context) {
    final p = producto;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DetalleProductoScreen(productoId: p.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              SizedBox(
                width: 48,
                height: 48,
                child: ImagenProducto(
                  categoria: p.categoria,
                  productoId: p.id,
                  tamanoIcono: 28,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.nombre,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
              const SizedBox(width: 8),
              PrecioTienda(p.precioMxn, tamano: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puente del chat a las pantallas «normales» de la app.
class _BotonAccion extends StatelessWidget {
  const _BotonAccion({required this.accion, this.folio});

  final String accion;
  final String? folio;

  @override
  Widget build(BuildContext context) {
    final (
      IconData icono,
      String texto,
      VoidCallback alPresionar,
    ) = switch (accion) {
      'consultar_folio' => (
        Icons.receipt_long_outlined,
        folio == null ? 'Consultar un folio' : 'Ver pedido $folio',
        () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ConsultaFolioScreen(folioInicial: folio),
          ),
        ),
      ),
      'recomendar' => (
        Icons.ac_unit,
        'Ir al carrito para recomendar',
        () => Navigator.pushNamed(context, Rutas.carrito),
      ),
      _ => (
        Icons.storefront_outlined,
        'Ver catálogo',
        () => Navigator.popUntil(context, (ruta) => ruta.isFirst),
      ),
    };
    return FilledButton.icon(
      onPressed: alPresionar,
      icon: Icon(icono, size: 18),
      label: Text(texto),
    );
  }
}

class _Entrada extends StatelessWidget {
  const _Entrada({
    required this.controlador,
    required this.enviando,
    required this.onEnviar,
  });

  final TextEditingController controlador;
  final bool enviando;
  final VoidCallback onEnviar;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colores.borde)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controlador,
                minLines: 1,
                maxLines: 4,
                maxLength: 500,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onEnviar(),
                decoration: const InputDecoration(
                  hintText: 'Escribe tu pregunta…',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Enviar',
              onPressed: enviando ? null : onEnviar,
              icon: const Icon(Icons.send),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoliosDelHistorial extends StatelessWidget {
  const _FoliosDelHistorial({required this.onElegir});

  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) {
    final folios = context.watch<HistorialFolios>().folios.take(5).toList();
    if (folios.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tus folios recientes:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in folios)
                ActionChip(
                  avatar: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: Text(f.folio),
                  onPressed: () => onElegir(f.folio),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
