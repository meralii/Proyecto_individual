import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/recomendacion.dart';
import '../services/api_service.dart';
import '../state/historial_folios.dart';
import '../widgets/estado_vista.dart';
import 'resultado_screen.dart';

/// Consulta un pedido guardado (`GET /cadena/api/pedidos/<folio>/`).
class ConsultaFolioScreen extends StatefulWidget {
  const ConsultaFolioScreen({super.key, this.folioInicial});

  /// Si viene (por ejemplo desde el chat del asistente), se busca al abrir.
  final String? folioInicial;

  @override
  State<ConsultaFolioScreen> createState() => _ConsultaFolioScreenState();
}

class _ConsultaFolioScreenState extends State<ConsultaFolioScreen> {
  final _folio = TextEditingController();
  bool _cargando = false;
  String? _error;
  Recomendacion? _pedido;

  @override
  void initState() {
    super.initState();
    final folio = widget.folioInicial;
    if (folio != null && folio.isNotEmpty) {
      _folio.text = folio;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _buscar();
      });
    }
  }

  @override
  void dispose() {
    _folio.dispose();
    super.dispose();
  }

  void _elegir(String folio) {
    _folio.text = folio;
    _buscar();
  }

  Future<void> _buscar() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _cargando = true;
      _error = null;
      _pedido = null;
    });
    final historial = context.read<HistorialFolios>();
    try {
      final pedido = await context.read<ApiService>().pedido(_folio.text);
      // Un folio que sí existe se recuerda en el historial del dispositivo.
      historial.recordar(pedido);
      if (!mounted) return;
      setState(() => _pedido = pedido);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Consulta por folio')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _folio,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 8,
                  onSubmitted: (_) => _buscar(),
                  decoration: const InputDecoration(
                    labelText: 'Folio (8 caracteres)',
                    prefixIcon: Icon(Icons.confirmation_number_outlined),
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _cargando ? null : _buscar,
                child: const Text('Buscar'),
              ),
            ],
          ),
          if (_pedido == null && !_cargando) _Recientes(onElegir: _elegir),
          const SizedBox(height: 16),
          if (_cargando)
            const Padding(
              padding: EdgeInsets.only(top: 32),
              child: VistaCargando(mensaje: 'Buscando pedido…'),
            ),
          if (_error != null) BandaError(_error!),
          if (_pedido != null) VistaRecomendacion(recomendacion: _pedido!),
        ],
      ),
    );
  }
}

/// Chips con los últimos folios del historial para no tener que escribirlos.
class _Recientes extends StatelessWidget {
  const _Recientes({required this.onElegir});

  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) {
    final folios = context.watch<HistorialFolios>().folios.take(6).toList();
    if (folios.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Tus folios recientes',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in folios)
                ActionChip(
                  avatar: const Icon(Icons.receipt_long_outlined, size: 18),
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
