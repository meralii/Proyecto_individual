import 'package:flutter/material.dart';

/// Color, ícono y nombre legible de cada cadena de frío.
class InfoCadena {
  const InfoCadena(this.nombre, this.icono, this.color);

  final String nombre;
  final IconData icono;
  final Color color;

  static const Map<String, InfoCadena> todas = {
    'bolsa_termica': InfoCadena(
      'Bolsa térmica',
      Icons.shopping_bag_outlined,
      Color(0xFF2E7D32),
    ),
    'hielera_gel': InfoCadena(
      'Hielera con gel',
      Icons.inventory_2_outlined,
      Color(0xFF0277BD),
    ),
    'hielo_seco': InfoCadena('Hielo seco', Icons.ac_unit, Color(0xFF6A1B9A)),
    'camion_refrigerado': InfoCadena(
      'Camión refrigerado',
      Icons.local_shipping_outlined,
      Color(0xFF37474F),
    ),
  };

  static InfoCadena de(String cadena) =>
      todas[cadena] ?? InfoCadena(cadena, Icons.help_outline, Colors.grey);
}

/// Chip con el color e ícono de la cadena.
class ChipCadena extends StatelessWidget {
  const ChipCadena(
    this.cadena, {
    super.key,
    this.grande = false,
    this.tachado = false,
  });

  final String cadena;
  final bool grande;
  final bool tachado;

  @override
  Widget build(BuildContext context) {
    final info = InfoCadena.de(cadena);
    final color = tachado ? Colors.grey : info.color;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: grande ? 14 : 10,
        vertical: grande ? 8 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(info.icono, size: grande ? 22 : 16, color: color),
          const SizedBox(width: 6),
          Text(
            info.nombre,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: grande ? 17 : 13,
              decoration: tachado ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
