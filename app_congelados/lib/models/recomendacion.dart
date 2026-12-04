/// Respuesta de `POST /cadena/api/recomendar/` y `GET /cadena/api/pedidos/<folio>/`.
///
/// La app solo lee este JSON: el modelo, las reglas y el cálculo del slot
/// viven en el servidor.
class Recomendacion {
  const Recomendacion({
    required this.folio,
    required this.cadena,
    required this.motivo,
    required this.modelo,
    required this.modeloNombre,
    required this.preferidoPorModelo,
    required this.confianza,
    required this.corregidoPorReglas,
    required this.ranking,
    required this.descartados,
    required this.proceso,
    required this.plan,
    required this.entradas,
    required this.productos,
    this.creado,
  });

  final String folio;
  final String cadena;
  final String motivo;
  final String modelo;
  final String modeloNombre;
  final String preferidoPorModelo;
  final double confianza;
  final bool corregidoPorReglas;
  final List<ItemRanking> ranking;
  final List<Descartado> descartados;
  final List<PasoProceso> proceso;
  final PlanEntrega plan;
  final Map<String, dynamic> entradas;
  final List<ProductoPedido> productos;
  final DateTime? creado;

  /// Razón concreta por la que se descartó lo que prefería el modelo.
  String? get razonCorreccion {
    for (final d in descartados) {
      if (d.cadena == preferidoPorModelo) return d.razon;
    }
    return descartados.isEmpty ? null : descartados.first.razon;
  }

  factory Recomendacion.fromJson(Map<String, dynamic> json) {
    List<T> lista<T>(String clave, T Function(Map<String, dynamic>) crear) {
      final datos = json[clave] as List<dynamic>? ?? const [];
      return datos.map((e) => crear(e as Map<String, dynamic>)).toList();
    }

    return Recomendacion(
      folio: json['folio'] as String,
      cadena: json['cadena'] as String,
      motivo: (json['motivo'] ?? '') as String,
      modelo: (json['modelo'] ?? 'arbol') as String,
      modeloNombre: (json['modelo_nombre'] ?? json['modelo'] ?? '') as String,
      preferidoPorModelo: json['preferido_por_modelo'] as String,
      confianza: (json['confianza'] as num).toDouble(),
      corregidoPorReglas: json['corregido_por_reglas'] == true,
      ranking: lista('ranking', ItemRanking.fromJson),
      descartados: lista('descartados', Descartado.fromJson),
      proceso: lista('proceso', PasoProceso.fromJson),
      plan: PlanEntrega.fromJson(json['plan'] as Map<String, dynamic>),
      entradas: Map<String, dynamic>.from(
        json['entradas'] as Map<String, dynamic>? ?? const {},
      ),
      productos: lista('productos', ProductoPedido.fromJson),
      creado: json['creado'] == null
          ? null
          : DateTime.tryParse(json['creado'] as String),
    );
  }
}

class ItemRanking {
  const ItemRanking({required this.cadena, required this.confianza});

  final String cadena;
  final double confianza;

  factory ItemRanking.fromJson(Map<String, dynamic> json) => ItemRanking(
    cadena: json['cadena'] as String,
    confianza: (json['confianza'] as num).toDouble(),
  );
}

class Descartado {
  const Descartado({
    required this.cadena,
    required this.confianza,
    required this.razon,
  });

  final String cadena;
  final double confianza;
  final String razon;

  factory Descartado.fromJson(Map<String, dynamic> json) => Descartado(
    cadena: json['cadena'] as String,
    confianza: (json['confianza'] as num).toDouble(),
    razon: json['razon'] as String,
  );
}

class PasoProceso {
  const PasoProceso({
    required this.paso,
    required this.titulo,
    required this.detalle,
  });

  final int paso;
  final String titulo;
  final String detalle;

  factory PasoProceso.fromJson(Map<String, dynamic> json) => PasoProceso(
    paso: (json['paso'] as num).toInt(),
    titulo: json['titulo'] as String,
    detalle: json['detalle'] as String,
  );
}

class SlotEntrega {
  const SlotEntrega({
    required this.dia,
    required this.diaSiguiente,
    required this.inicio,
    required this.fin,
    required this.texto,
  });

  final String dia;
  final bool diaSiguiente;
  final String inicio;
  final String fin;
  final String texto;

  factory SlotEntrega.fromJson(Map<String, dynamic> json) => SlotEntrega(
    dia: json['dia'] as String,
    diaSiguiente: json['dia_siguiente'] == true,
    inicio: json['inicio'] as String,
    fin: json['fin'] as String,
    texto: json['texto'] as String,
  );
}

class PlanEntrega {
  const PlanEntrega({
    required this.cadena,
    required this.minutos,
    required this.empaque,
    required this.margenAutonomiaMin,
    required this.costoExtraMxn,
    required this.indicacion,
    required this.slot,
    this.destino,
  });

  final String cadena;
  final int minutos;
  final String empaque;
  final int margenAutonomiaMin;
  final double costoExtraMxn;
  final String indicacion;
  final SlotEntrega slot;

  /// Solo en pedidos hechos con dirección (lo calcula el backend).
  final DestinoEntrega? destino;

  factory PlanEntrega.fromJson(Map<String, dynamic> json) => PlanEntrega(
    cadena: json['cadena'] as String,
    minutos: (json['minutos'] as num).toInt(),
    empaque: json['empaque'] as String,
    margenAutonomiaMin: (json['margen_autonomia_min'] as num).toInt(),
    costoExtraMxn: (json['costo_extra_mxn'] as num).toDouble(),
    indicacion: json['indicacion'] as String,
    slot: SlotEntrega.fromJson(json['slot'] as Map<String, dynamic>),
    destino: json['destino'] == null
        ? null
        : DestinoEntrega.fromJson(json['destino'] as Map<String, dynamic>),
  );
}

/// Lo que el servidor calculó a partir de la dirección del cliente.
class DestinoEntrega {
  const DestinoEntrega({
    required this.direccion,
    required this.direccionEncontrada,
    required this.distanciaKm,
    required this.temperaturaAmbienteC,
    required this.horaSalida,
    required this.zonaDestino,
    required this.metodoDistancia,
    required this.temperaturaEstimada,
    required this.origen,
  });

  final String direccion;
  final String direccionEncontrada;
  final double distanciaKm;
  final double temperaturaAmbienteC;
  final int horaSalida;
  final String zonaDestino;
  final String metodoDistancia;
  final bool temperaturaEstimada;
  final String origen;

  bool get distanciaPorRuta => metodoDistancia == 'ruta_osrm';

  factory DestinoEntrega.fromJson(Map<String, dynamic> json) => DestinoEntrega(
    direccion: (json['direccion'] ?? '') as String,
    direccionEncontrada: (json['direccion_encontrada'] ?? '') as String,
    distanciaKm: (json['distancia_km'] as num).toDouble(),
    temperaturaAmbienteC: (json['temperatura_ambiente_c'] as num).toDouble(),
    horaSalida: (json['hora_salida'] as num).toInt(),
    zonaDestino: (json['zona_destino'] ?? '') as String,
    metodoDistancia: (json['metodo_distancia'] ?? '') as String,
    temperaturaEstimada: json['temperatura_estimada'] == true,
    origen: (json['origen'] ?? '') as String,
  );
}

class ProductoPedido {
  const ProductoPedido({
    required this.id,
    required this.nombre,
    required this.cantidad,
  });

  final int id;
  final String nombre;
  final int cantidad;

  factory ProductoPedido.fromJson(Map<String, dynamic> json) => ProductoPedido(
    id: (json['id'] as num).toInt(),
    nombre: json['nombre'] as String,
    cantidad: (json['cantidad'] as num).toInt(),
  );
}
