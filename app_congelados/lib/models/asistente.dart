import 'producto.dart';

/// Respuesta de POST /cadena/api/asistente/.
class RespuestaAsistente {
  const RespuestaAsistente({
    required this.intencion,
    required this.confianza,
    required this.respuesta,
    this.folio,
    this.accion,
    this.pedido,
    this.productos = const [],
    this.fuentes = const [],
    this.sugerencias = const [],
  });

  final String intencion;
  final double confianza;
  final String respuesta;
  final String? folio;

  /// Pantalla «normal» que conviene abrir: consultar_folio, recomendar,
  /// catalogo o null.
  final String? accion;
  final PedidoResumen? pedido;
  final List<Producto> productos;
  final List<FuenteCorpus> fuentes;
  final List<String> sugerencias;

  factory RespuestaAsistente.fromJson(Map<String, dynamic> json) {
    List<dynamic> lista(String clave) => (json[clave] as List<dynamic>?) ?? [];
    return RespuestaAsistente(
      intencion: (json['intencion'] ?? 'no_se') as String,
      confianza: (json['confianza'] as num? ?? 0).toDouble(),
      respuesta: (json['respuesta'] ?? '') as String,
      folio: json['folio'] as String?,
      accion: json['accion'] as String?,
      pedido: json['pedido'] == null
          ? null
          : PedidoResumen.fromJson(json['pedido'] as Map<String, dynamic>),
      productos: lista('productos')
          .map((e) => Producto.fromJson(e as Map<String, dynamic>))
          .toList(),
      fuentes: lista('fuentes')
          .map((e) => FuenteCorpus.fromJson(e as Map<String, dynamic>))
          .toList(),
      sugerencias: lista('sugerencias').map((e) => e.toString()).toList(),
    );
  }
}

/// Lo esencial de un pedido para mostrarlo en el chat.
class PedidoResumen {
  const PedidoResumen({
    required this.folio,
    required this.cadena,
    required this.cadenaNombre,
    required this.slot,
    required this.corregidoPorReglas,
  });

  final String folio;
  final String cadena;
  final String cadenaNombre;
  final String slot;
  final bool corregidoPorReglas;

  factory PedidoResumen.fromJson(Map<String, dynamic> json) {
    return PedidoResumen(
      folio: json['folio'] as String,
      cadena: json['cadena'] as String,
      cadenaNombre: (json['cadena_nombre'] ?? json['cadena']) as String,
      slot: (json['slot'] ?? '') as String,
      corregidoPorReglas: json['corregido_por_reglas'] == true,
    );
  }
}

/// Documento del corpus de la tienda que se citó en la respuesta.
class FuenteCorpus {
  const FuenteCorpus({
    required this.documento,
    required this.titulo,
    required this.seccion,
  });

  final String documento;
  final String titulo;
  final String seccion;

  factory FuenteCorpus.fromJson(Map<String, dynamic> json) {
    return FuenteCorpus(
      documento: (json['documento'] ?? '') as String,
      titulo: (json['titulo'] ?? '') as String,
      seccion: (json['seccion'] ?? '') as String,
    );
  }
}
