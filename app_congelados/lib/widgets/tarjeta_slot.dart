import 'package:flutter/material.dart';

import '../models/recomendacion.dart';

/// Slot de entrega destacado. Si se pasó al día siguiente se pinta en ámbar.
class TarjetaSlot extends StatelessWidget {
  const TarjetaSlot({super.key, required this.slot});

  final SlotEntrega slot;

  @override
  Widget build(BuildContext context) {
    final color = slot.diaSiguiente
        ? const Color(0xFFB26A00)
        : Theme.of(context).colorScheme.primary;
    return Container(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schedule, color: color),
                const SizedBox(width: 8),
                Text(
                  'SLOT DE ENTREGA',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              slot.texto,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.bold),
            ),
            if (slot.diaSiguiente)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Se pasó al día siguiente porque la ventana terminaba '
                  'después de las 21 h.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
