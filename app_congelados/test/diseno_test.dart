import 'package:app_congelados/models/producto.dart';
import 'package:app_congelados/screens/carrito_screen.dart';
import 'package:app_congelados/screens/datos_entrega_screen.dart';
import 'package:app_congelados/state/carrito.dart';
import 'package:app_congelados/tema.dart';
import 'package:app_congelados/widgets/encabezado_tienda.dart';
import 'package:app_congelados/widgets/tarjeta_producto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Pruebas de diseño: que la tarjeta y el encabezado no se desborden en
/// ancho de celular ni de escritorio (un overflow hace fallar la prueba).
const productoLargo = {
  'id': 8,
  'nombre': 'Hamburguesas de res con arrachera para asador (10 piezas)',
  'categoria': 'carnes',
  'categoria_nombre': 'Carnes',
  'temp_requerida_c': -18.0,
  'peso_kg': 1.1,
  'volumen_l': 1.8,
  'precio_mxn': 1189.5,
  'contiene_helado': true,
  'stock': 28,
  'descripcion': '',
};

Widget envolver(Widget hijo) => ChangeNotifierProvider(
  create: (_) => Carrito(),
  child: MaterialApp(
    theme: construirTema(),
    home: Scaffold(body: hijo),
  ),
);

void main() {
  for (final ancho in [175.0, 280.0]) {
    testWidgets('TarjetaProducto cabe en una columna de $ancho px', (
      tester,
    ) async {
      await tester.pumpWidget(
        envolver(
          Center(
            child: SizedBox(
              width: ancho,
              height: ancho + 215,
              child: TarjetaProducto(
                producto: Producto.fromJson(productoLargo),
                cantidadEnCarrito: 12,
                onAgregar: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('Agregar (12)'), findsOneWidget);
      expect(find.text('1189'), findsOneWidget);
      expect(find.text('50'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final tamano in [const Size(360, 800), const Size(1280, 800)]) {
    testWidgets('Encabezado y menú caben en ${tamano.width.toInt()} px', (
      tester,
    ) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final buscador = TextEditingController();
      await tester.pumpWidget(
        envolver(
          Column(
            children: [
              EncabezadoTienda(
                buscador: buscador,
                onCambio: (_) {},
                onBuscar: () {},
                onLimpiar: () {},
              ),
              BarraMenu(
                opciones: {null: 'Todo', ...categorias},
                seleccionada: 'helado',
                onSeleccionar: (_) {},
              ),
            ],
          ),
        ),
      );
      expect(find.text('Súper Congelados'), findsOneWidget);
      expect(find.text('Departamentos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final tamano in [const Size(360, 800), const Size(1280, 800)]) {
    testWidgets('Carrito cabe en ${tamano.width.toInt()} px', (tester) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final carrito = Carrito()..agregar(Producto.fromJson(productoLargo), 12);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: carrito,
          child: MaterialApp(
            theme: construirTema(),
            home: const CarritoScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('12 artículos'), findsOneWidget);
      expect(find.text('Continuar'), findsOneWidget);
      expect(find.text('Eliminar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final tamano in [const Size(360, 800), const Size(1280, 800)]) {
    testWidgets('Finalizar pedido cabe en ${tamano.width.toInt()} px', (
      tester,
    ) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final carrito = Carrito()..agregar(Producto.fromJson(productoLargo), 3);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: carrito,
          child: MaterialApp(
            theme: construirTema(),
            home: const DatosEntregaScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Forma de entrega'), findsOneWidget);
      expect(find.text('Tus productos (3)'), findsOneWidget);
      // En celular el resumen queda abajo: hay que desplazarse para verlo.
      await tester.scrollUntilVisible(
        find.text('Regresar al carrito'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Resumen de compra'), findsOneWidget);
      expect(find.text('\$3568.50'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }
}
