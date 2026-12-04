import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dirección por defecto del backend Django.
///
/// 10.0.2.2 es la IP con la que el emulador de Android ve el `localhost` de la
/// computadora. En un celular físico hay que poner la IP de la PC en la red
/// (por ejemplo http://192.168.1.50:8000) desde la pantalla de Ajustes.
const String baseUrlPorDefecto = 'http://10.0.2.2:8000';

const String _claveBaseUrl = 'base_url';

/// Configuración de la app que el usuario puede cambiar (estado global).
class Config extends ChangeNotifier {
  Config({String? baseUrl}) : _baseUrl = baseUrl ?? baseUrlPorDefecto;

  String _baseUrl;

  String get baseUrl => _baseUrl;

  /// Lee la URL guardada con shared_preferences (si existe).
  static Future<Config> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    return Config(baseUrl: prefs.getString(_claveBaseUrl));
  }

  Future<void> cambiarBaseUrl(String nueva) async {
    var limpia = nueva.trim();
    while (limpia.endsWith('/')) {
      limpia = limpia.substring(0, limpia.length - 1);
    }
    if (!limpia.startsWith('http://') && !limpia.startsWith('https://')) {
      limpia = 'http://$limpia';
    }
    _baseUrl = limpia;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveBaseUrl, limpia);
    notifyListeners();
  }

  Future<void> restablecer() => cambiarBaseUrl(baseUrlPorDefecto);
}
