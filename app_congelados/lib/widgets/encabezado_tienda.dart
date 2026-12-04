import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../state/carrito.dart';
import '../tema.dart';

/// Encabezado azul de la tienda: logo, buscador en píldora y accesos
/// (consulta de folio, ajustes y carrito con su total).
class EncabezadoTienda extends StatelessWidget {
  const EncabezadoTienda({
    super.key,
    required this.buscador,
    required this.onCambio,
    required this.onBuscar,
    required this.onLimpiar,
  });

  final TextEditingController buscador;
  final ValueChanged<String> onCambio;
  final VoidCallback onBuscar;
  final VoidCallback onLimpiar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colores.azul,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, medidas) {
            final ancho = medidas.maxWidth >= 860;
            final buscar = _Buscador(
              controlador: buscador,
              onCambio: onCambio,
              onBuscar: onBuscar,
              onLimpiar: onLimpiar,
            );
            if (ancho) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    const LogoTienda(),
                    const SizedBox(width: 28),
                    Expanded(child: buscar),
                    const SizedBox(width: 20),
                    // Con 3 accesos el texto cabe desde 1100 px; entre 860
                    // y 1100 px se muestran solo los íconos.
                    _Accesos(conTexto: medidas.maxWidth >= 1100),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 12),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: LogoTienda(),
                        ),
                      ),
                      _Accesos(conTexto: false),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: buscar,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Buscador extends StatelessWidget {
  const _Buscador({
    required this.controlador,
    required this.onCambio,
    required this.onBuscar,
    required this.onLimpiar,
  });

  final TextEditingController controlador;
  final ValueChanged<String> onCambio;
  final VoidCallback onBuscar;
  final VoidCallback onLimpiar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
      ),
      padding: const EdgeInsets.only(left: 20, right: 5),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controlador,
              onChanged: onCambio,
              onSubmitted: (_) => onBuscar(),
              style: const TextStyle(fontSize: 16, color: Colores.texto),
              decoration: const InputDecoration(
                hintText: 'Buscar congelados, carnes, helados…',
                hintStyle: TextStyle(color: Colores.textoSuave),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controlador,
            builder: (context, valor, _) => valor.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Limpiar',
                    icon: const Icon(Icons.close, color: Colores.textoSuave),
                    onPressed: onLimpiar,
                  ),
          ),
          Material(
            color: Colores.azulOscuro,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onBuscar,
              child: const SizedBox(
                width: 38,
                height: 38,
                child: Icon(Icons.search, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Accesos extends StatelessWidget {
  const _Accesos({required this.conTexto});

  final bool conTexto;

  @override
  Widget build(BuildContext context) {
    final carrito = context.watch<Carrito>();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Acceso(
          icono: Icons.support_agent,
          arriba: 'Pregúntale al',
          abajo: 'Asistente',
          conTexto: conTexto,
          onTap: () => Navigator.pushNamed(context, Rutas.asistente),
        ),
        _Acceso(
          icono: Icons.history,
          arriba: 'Tus pedidos',
          abajo: 'Mis folios',
          conTexto: conTexto,
          onTap: () => Navigator.pushNamed(context, Rutas.historial),
        ),
        _Acceso(
          icono: Icons.settings_outlined,
          arriba: 'Conexión',
          abajo: 'Ajustes',
          conTexto: conTexto,
          onTap: () => Navigator.pushNamed(context, Rutas.ajustes),
        ),
        InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => Navigator.pushNamed(context, Rutas.carrito),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Badge(
                  label: Text('${carrito.totalArticulos}'),
                  offset: const Offset(8, -6),
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                Text(
                  '\$${carrito.totalMxn.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Acceso extends StatelessWidget {
  const _Acceso({
    required this.icono,
    required this.arriba,
    required this.abajo,
    required this.conTexto,
    required this.onTap,
  });

  final IconData icono;
  final String arriba;
  final String abajo;
  final bool conTexto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (!conTexto) {
      return IconButton(
        tooltip: '$arriba $abajo',
        onPressed: onTap,
        icon: Icon(icono, color: Colors.white),
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Icon(icono, color: Colors.white, size: 20),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  arriba,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                Text(
                  abajo,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra de menú clara bajo el encabezado: "Departamentos" + categorías.
class BarraMenu extends StatelessWidget {
  const BarraMenu({
    super.key,
    required this.opciones,
    required this.seleccionada,
    required this.onSeleccionar,
  });

  /// {clave: nombre}; la clave null significa "todas".
  final Map<String?, String> opciones;
  final String? seleccionada;
  final ValueChanged<String?> onSeleccionar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: const BoxDecoration(
        color: Color(0xFFF2F8FD),
        border: Border(bottom: BorderSide(color: Colores.borde)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          InkWell(
            onTap: () => onSeleccionar(null),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.grid_view_outlined,
                    size: 20,
                    color: Colores.azulOscuro,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'Departamentos',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: Colores.azulOscuro,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Center(
            child: Text(
              '|',
              style: TextStyle(color: Colores.textoSuave, fontSize: 18),
            ),
          ),
          for (final opcion in opciones.entries)
            _EnlaceMenu(
              texto: opcion.value,
              activo: opcion.key == seleccionada,
              onTap: () => onSeleccionar(opcion.key),
            ),
        ],
      ),
    );
  }
}

class _EnlaceMenu extends StatelessWidget {
  const _EnlaceMenu({
    required this.texto,
    required this.activo,
    required this.onTap,
  });

  final String texto;
  final bool activo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: activo ? Colores.azul : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Text(
          texto,
          style: TextStyle(
            fontSize: 15,
            color: activo ? Colores.azulOscuro : Colores.texto,
            fontWeight: activo ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

/// Panel lateral de filtros (solo en pantallas anchas), con secciones
/// plegables como "Departamento".
class PanelFiltros extends StatelessWidget {
  const PanelFiltros({
    super.key,
    required this.opciones,
    required this.seleccionada,
    required this.onSeleccionar,
  });

  final Map<String?, String> opciones;
  final String? seleccionada;
  final ValueChanged<String?> onSeleccionar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Colores.borde)),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              initiallyExpanded: true,
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Departamento',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              children: [
                for (final opcion in opciones.entries)
                  InkWell(
                    onTap: () => onSeleccionar(opcion.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            opcion.key == seleccionada
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            size: 20,
                            color: opcion.key == seleccionada
                                ? Colores.azul
                                : Colores.textoSuave,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            opcion.value,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
        ],
      ),
    );
  }
}
