import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/recomendacion.dart';
import '../widgets/chip_cadena.dart';
import '../widgets/lista_proceso.dart';
import '../widgets/tarjeta_slot.dart';

/// Pantalla que muestra la recomendación recién creada.
class ResultadoScreen extends StatelessWidget {
  const ResultadoScreen({super.key, required this.recomendacion});

  final Recomendacion recomendacion;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recomendación')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: VistaRecomendacion(recomendacion: recomendacion),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () =>
                Navigator.popUntil(context, (ruta) => ruta.isFirst),
            icon: const Icon(Icons.storefront),
            label: const Text('Volver al catálogo'),
          ),
        ),
      ),
    );
  }
}

/// Contenido de una recomendación. Se reutiliza en Resultado y en Consulta
/// por folio (composición de widgets).
class VistaRecomendacion extends StatelessWidget {
  const VistaRecomendacion({super.key, required this.recomendacion});

  final Recomendacion recomendacion;

  @override
  Widget build(BuildContext context) {
    final r = recomendacion;
    final tema = Theme.of(context);
    final titulo = tema.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.bold,
    );
    final nombresDescartados = r.descartados.map((d) => d.cadena).toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Folio(folio: r.folio),
        const SizedBox(height: 16),
        Text('Cadena de frío recomendada', style: titulo),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: ChipCadena(r.cadena, grande: true),
        ),
        const SizedBox(height: 12),
        Text(
          r.corregidoPorReglas
              ? 'Confianza del modelo en la cadena final: '
                    '${(r.confianza * 100).round()} %'
              : 'Confianza del modelo: ${(r.confianza * 100).round()} %',
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: r.confianza,
            minHeight: 10,
            color: InfoCadena.de(r.cadena).color,
          ),
        ),
        const SizedBox(height: 8),
        Text(r.motivo, style: tema.textTheme.bodySmall),
        if (r.corregidoPorReglas) ...[
          const SizedBox(height: 12),
          _AvisoCorreccion(recomendacion: r),
        ],
        const SizedBox(height: 16),
        TarjetaSlot(slot: r.plan.slot),
        if (r.plan.destino != null) ...[
          const SizedBox(height: 16),
          Text('Entrega a', style: titulo),
          _TarjetaDestino(destino: r.plan.destino!),
        ],
        const SizedBox(height: 16),
        Text('Plan', style: titulo),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: Text('${r.plan.minutos} min de traslado'),
                subtitle: Text(
                  'Margen de autonomía: ${r.plan.margenAutonomiaMin} min',
                ),
              ),
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: Text(r.plan.empaque),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(r.plan.indicacion),
              ),
              ListTile(
                leading: const Icon(Icons.attach_money),
                title: Text(
                  'Costo extra: \$${r.plan.costoExtraMxn.toStringAsFixed(2)} MXN',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Ranking del modelo', style: titulo),
        const SizedBox(height: 8),
        for (final item in r.ranking)
          _BarraRanking(
            item: item,
            descartada: nombresDescartados.contains(item.cadena),
          ),
        if (r.descartados.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Descartadas por las reglas', style: titulo),
          for (final d in r.descartados)
            Card(
              child: ListTile(
                leading: Icon(Icons.block, color: tema.colorScheme.error),
                title: ChipCadena(d.cadena, tachado: true),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${(d.confianza * 100).round()} % · ${d.razon}'),
                ),
              ),
            ),
        ],
        if (r.productos.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Productos', style: titulo),
          for (final p in r.productos) Text('• ${p.cantidad} × ${p.nombre}'),
        ],
        const SizedBox(height: 16),
        Text('Proceso paso a paso', style: titulo),
        const SizedBox(height: 8),
        ListaProceso(pasos: r.proceso),
      ],
    );
  }
}

class _Folio extends StatelessWidget {
  const _Folio({required this.folio});

  final String folio;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Card(
      color: esquema.secondaryContainer,
      child: ListTile(
        leading: const Icon(Icons.confirmation_number_outlined),
        title: const Text('Folio del pedido'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              folio,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const Text(
              'Queda guardado en Mis folios.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Copiar',
          icon: const Icon(Icons.copy),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: folio));
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Folio copiado')));
          },
        ),
      ),
    );
  }
}

class _AvisoCorreccion extends StatelessWidget {
  const _AvisoCorreccion({required this.recomendacion});

  final Recomendacion recomendacion;

  @override
  Widget build(BuildContext context) {
    final preferido = InfoCadena.de(recomendacion.preferidoPorModelo).nombre;
    final razon = recomendacion.razonCorreccion ?? 'ninguna cadena era posible';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E8),
        border: const Border(
          left: BorderSide(color: Color(0xFF8A4500), width: 4),
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.gavel, color: Color(0xFF8A4500)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'El modelo prefería $preferido; las reglas lo corrigieron '
              'porque $razon.',
              style: const TextStyle(color: Color(0xFF5C3A00)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarraRanking extends StatelessWidget {
  const _BarraRanking({required this.item, required this.descartada});

  final ItemRanking item;
  final bool descartada;

  @override
  Widget build(BuildContext context) {
    final info = InfoCadena.de(item.cadena);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: Text(
              info.nombre,
              style: TextStyle(
                decoration: descartada ? TextDecoration.lineThrough : null,
                color: descartada ? Colors.grey : null,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: item.confianza,
                minHeight: 8,
                color: descartada ? Colors.grey : info.color,
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '${(item.confianza * 100).round()} %',
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que el servidor calculó con la dirección del cliente.
class _TarjetaDestino extends StatelessWidget {
  const _TarjetaDestino({required this.destino});

  final DestinoEntrega destino;

  static const _zonas = {
    'centro': 'Centro',
    'periferia': 'Periferia',
    'rural': 'Rural',
  };

  @override
  Widget build(BuildContext context) {
    final d = destino;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: Text(d.direccion),
            subtitle: d.direccionEncontrada.isEmpty
                ? null
                : Text('Ubicada como: ${d.direccionEncontrada}'),
          ),
          ListTile(
            leading: const Icon(Icons.route),
            title: Text(
              '${d.distanciaKm.toStringAsFixed(1)} km desde la tienda',
            ),
            subtitle: Text(
              d.distanciaPorRuta
                  ? 'Distancia por calle (ruta calculada)'
                  : 'Distancia aproximada (línea recta × 1.3)',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.wb_sunny_outlined),
            title: Text(
              '${d.temperaturaAmbienteC.toStringAsFixed(1)} °C hoy a las '
              '${d.horaSalida.toString().padLeft(2, '0')}:00',
            ),
            subtitle: Text(
              d.temperaturaEstimada
                  ? 'No se pudo consultar el clima; se asumió un día caluroso'
                  : 'Pronóstico del clima en el destino',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.map_outlined),
            title: Text('Zona: ${_zonas[d.zonaDestino] ?? d.zonaDestino}'),
            subtitle: const Text('Según la distancia desde la tienda'),
          ),
        ],
      ),
    );
  }
}
