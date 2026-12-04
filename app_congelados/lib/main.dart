import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'screens/ajustes_screen.dart';
import 'screens/asistente_screen.dart';
import 'screens/carrito_screen.dart';
import 'screens/catalogo_screen.dart';
import 'screens/historial_folios_screen.dart';
import 'services/api_service.dart';
import 'state/carrito.dart';
import 'state/chat.dart';
import 'state/historial_folios.dart';
import 'tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = await Config.cargar();
  final historial = await HistorialFolios.cargar();
  runApp(AppCongelados(config: config, historial: historial));
}

/// Rutas con nombre de las pantallas principales. Detalle, datos de entrega
/// y resultado se abren con Navigator.push porque reciben argumentos.
class Rutas {
  static const catalogo = '/';
  static const carrito = '/carrito';
  static const ajustes = '/ajustes';
  static const asistente = '/asistente';
  static const historial = '/historial';
}

class AppCongelados extends StatelessWidget {
  const AppCongelados({super.key, required this.config, this.historial});

  final Config config;
  final HistorialFolios? historial;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<Config>.value(value: config),
        ChangeNotifierProvider<Carrito>(create: (_) => Carrito()),
        // La conversación con el asistente sobrevive a la navegación.
        ChangeNotifierProvider<Chat>(create: (_) => Chat()),
        // Folios de este dispositivo (guardados con shared_preferences).
        ChangeNotifierProvider<HistorialFolios>(
          create: (_) => historial ?? HistorialFolios(),
        ),
        // El repositorio se reconstruye cuando cambia la URL en Ajustes.
        ProxyProvider<Config, ApiService>(
          update: (_, config, _) => ApiService(config.baseUrl),
        ),
      ],
      child: MaterialApp(
        title: 'Congelados',
        debugShowCheckedModeBanner: false,
        theme: construirTema(),
        initialRoute: Rutas.catalogo,
        routes: {
          Rutas.catalogo: (_) => const CatalogoScreen(),
          Rutas.carrito: (_) => const CarritoScreen(),
          Rutas.ajustes: (_) => const AjustesScreen(),
          Rutas.asistente: (_) => const AsistenteScreen(),
          Rutas.historial: (_) => const HistorialFoliosScreen(),
        },
      ),
    );
  }
}
