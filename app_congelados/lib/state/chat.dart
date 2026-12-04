import 'package:flutter/foundation.dart';

import '../models/asistente.dart';
import '../services/api_service.dart';

enum Rol { comprador, asistente }

/// Un globo del chat. Si [error] no es null, el envío falló (estado de red).
class MensajeChat {
  const MensajeChat({
    required this.rol,
    required this.texto,
    this.respuesta,
    this.error,
  });

  final Rol rol;
  final String texto;
  final RespuestaAsistente? respuesta;
  final String? error;
}

/// Conversación con el asistente. Vive en un Provider para que no se pierda
/// al ir al catálogo, al carrito o a consultar un folio y volver.
class Chat extends ChangeNotifier {
  final List<MensajeChat> _mensajes = [];
  bool _enviando = false;

  List<MensajeChat> get mensajes => List.unmodifiable(_mensajes);
  bool get enviando => _enviando;
  bool get vacio => _mensajes.isEmpty;

  Future<void> enviar(ApiService api, String texto) async {
    final limpio = texto.trim();
    if (limpio.isEmpty || _enviando) return;
    _mensajes.add(MensajeChat(rol: Rol.comprador, texto: limpio));
    await _preguntar(api, limpio);
  }

  /// Reintenta la última pregunta que falló por red.
  Future<void> reintentar(ApiService api) async {
    if (_enviando || _mensajes.isEmpty || _mensajes.last.error == null) return;
    _mensajes.removeLast();
    final pregunta = _mensajes.lastWhere((m) => m.rol == Rol.comprador).texto;
    await _preguntar(api, pregunta);
  }

  Future<void> _preguntar(ApiService api, String texto) async {
    _enviando = true;
    notifyListeners();
    try {
      final respuesta = await api.preguntar(texto);
      _mensajes.add(
        MensajeChat(
          rol: Rol.asistente,
          texto: respuesta.respuesta,
          respuesta: respuesta,
        ),
      );
    } on ApiException catch (e) {
      _mensajes.add(
        MensajeChat(rol: Rol.asistente, texto: e.mensaje, error: e.mensaje),
      );
    } finally {
      _enviando = false;
      notifyListeners();
    }
  }

  void limpiar() {
    _mensajes.clear();
    notifyListeners();
  }
}
