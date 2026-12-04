import 'package:flutter/material.dart';

import '../models/recomendacion.dart';

/// Pasos 1-6 que explica el backend (vista → modelo → reglas → estrategia).
class ListaProceso extends StatelessWidget {
  const ListaProceso({super.key, required this.pasos});

  final List<PasoProceso> pasos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      children: [
        for (final paso in pasos)
          Card(
            elevation: 0,
            color: tema.colorScheme.surfaceContainerLow,
            child: ListTile(
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: tema.colorScheme.primary,
                child: Text(
                  '${paso.paso}',
                  style: TextStyle(
                    color: tema.colorScheme.onPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(paso.titulo),
              subtitle: Text(paso.detalle),
            ),
          ),
      ],
    );
  }
}
