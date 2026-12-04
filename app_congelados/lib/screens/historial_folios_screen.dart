import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/historial_folios.dart';
import '../tema.dart';
import '../widgets/chip_cadena.dart';
import 'consulta_folio_screen.dart';

/// «Mis folios»: los pedidos hechos o consultados en este dispositivo.
/// Tocar uno abre la consulta por folio con el detalle que trae el backend.
class HistorialFoliosScreen extends StatelessWidget {
  const HistorialFoliosScreen({super.key});

  Future<void> _borrarTodo(BuildContext context) async {
    final historial = context.read<HistorialFolios>();
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contexto) => AlertDialog(
        title: const Text('Borrar historial'),
        content: const Text(
          'Se quitan los folios de este dispositivo. Los pedidos siguen '
          'guardados en el servidor y puedes consultarlos si tienes el folio.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexto, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(contexto, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (confirmar == true) await historial.borrarTodo();
  }

  @override
  Widget build(BuildContext context) {
    final historial = context.watch<HistorialFolios>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis folios'),
        actions: [
          if (!historial.vacio)
            IconButton(
              tooltip: 'Borrar historial',
              icon: const Icon(Icons.delete_sweep),
              onPressed: () => _borrarTodo(context),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // Para folios que no están en este dispositivo (otro
              // celular, historial borrado…).
              const _BuscarFolio(),
              if (historial.vacio) const _SinFolios(),
              if (!historial.vacio)
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text(
                    'Se guardan los pedidos que haces o consultas desde '
                    'este dispositivo. Toca uno para ver el detalle.',
                    style: TextStyle(color: Colores.textoSuave),
                  ),
                ),
              for (final f in historial.folios)
                _TarjetaFolio(
                  folio: f,
                  onQuitar: () => historial.quitar(f.folio),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo para consultar un folio escrito a mano.
class _BuscarFolio extends StatefulWidget {
  const _BuscarFolio();

  @override
  State<_BuscarFolio> createState() => _BuscarFolioState();
}

class _BuscarFolioState extends State<_BuscarFolio> {
  final _folio = TextEditingController();

  @override
  void dispose() {
    _folio.dispose();
    super.dispose();
  }

  void _buscar() {
    final folio = _folio.text.trim().toUpperCase();
    if (folio.isEmpty) return;
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ConsultaFolioScreen(folioInicial: folio),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '¿Tienes un folio que no está en la lista?',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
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
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _buscar, child: const Text('Buscar')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SinFolios extends StatelessWidget {
  const _SinFolios();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history, size: 72, color: Colores.textoSuave),
            SizedBox(height: 12),
            Text(
              'Aún no tienes folios guardados.\nCuando hagas un pedido o '
              'consultes un folio, aparecerá aquí.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colores.texto),
            ),
          ],
        ),
      ),
    );
  }
}

String _fecha(DateTime f) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}';
}

class _TarjetaFolio extends StatelessWidget {
  const _TarjetaFolio({required this.folio, required this.onQuitar});

  final FolioGuardado folio;
  final VoidCallback onQuitar;

  @override
  Widget build(BuildContext context) {
    final f = folio;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ConsultaFolioScreen(folioInicial: f.folio),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SelectableText(
                          f.folio,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                            color: Colores.azulOscuro,
                          ),
                        ),
                        if (f.cadena.isNotEmpty) ChipCadena(f.cadena),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _fecha(f.fecha),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colores.textoSuave,
                      ),
                    ),
                    if (f.slot.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule,
                            size: 16,
                            color: Colores.azulOscuro,
                          ),
                          const SizedBox(width: 6),
                          Flexible(child: Text('Entrega: ${f.slot}')),
                        ],
                      ),
                    ],
                    if (f.resumen.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        f.resumen,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: 'Copiar folio',
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: f.folio));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Folio ${f.folio} copiado')),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Quitar del historial',
                    icon: const Icon(Icons.close),
                    onPressed: onQuitar,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
