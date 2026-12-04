import 'package:flutter/material.dart';

/// Paleta y tema visual de la tienda (estilo súper en línea: encabezado azul,
/// acentos amarillos, tarjetas blancas y botones en forma de píldora).
class Colores {
  static const azul = Color(0xFF0071DC);
  static const azulOscuro = Color(0xFF004F9A);
  static const azulClaro = Color(0xFFE6F1FC);
  static const amarillo = Color(0xFFFFC220);
  static const texto = Color(0xFF2E2F32);
  static const textoSuave = Color(0xFF74767C);
  static const borde = Color(0xFFE3E4E5);
  static const fondo = Color(0xFFF2F2F2);
  static const verde = Color(0xFF2A8703);
  static const rojo = Color(0xFFDE1C24);
}

ThemeData construirTema() {
  final esquema = ColorScheme.fromSeed(
    seedColor: Colores.azul,
    primary: Colores.azul,
    onPrimary: Colors.white,
    secondary: Colores.amarillo,
    onSecondary: Colores.texto,
    surface: Colors.white,
    onSurface: Colores.texto,
    error: Colores.rojo,
  );

  const pildora = StadiumBorder();

  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    scaffoldBackgroundColor: Colores.fondo,
    dividerColor: Colores.borde,
    appBarTheme: const AppBarThemeData(
      backgroundColor: Colores.azul,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colores.borde),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colores.azul,
        foregroundColor: Colors.white,
        shape: pildora,
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colores.texto,
        side: const BorderSide(color: Colores.texto),
        shape: pildora,
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colores.texto,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          decoration: TextDecoration.underline,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colores.textoSuave),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colores.textoSuave),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colores.azul, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: Colores.azulClaro,
      side: const BorderSide(color: Colores.borde),
      shape: pildora,
      labelStyle: const TextStyle(
        color: Colores.texto,
        fontWeight: FontWeight.w600,
      ),
      checkmarkColor: Colores.azul,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (estados) => estados.contains(WidgetState.selected)
              ? Colores.azulClaro
              : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (estados) => estados.contains(WidgetState.selected)
              ? Colores.azulOscuro
              : Colores.texto,
        ),
        side: WidgetStateProperty.resolveWith(
          (estados) => BorderSide(
            color: estados.contains(WidgetState.selected)
                ? Colores.azul
                : Colores.borde,
            width: estados.contains(WidgetState.selected) ? 2 : 1,
          ),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: Colores.azul,
      thumbColor: Colores.azul,
      inactiveTrackColor: Colores.borde,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Colores.azul,
      linearTrackColor: Colores.borde,
    ),
    badgeTheme: const BadgeThemeData(
      backgroundColor: Colores.amarillo,
      textColor: Colores.texto,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Colores.texto,
      behavior: SnackBarBehavior.floating,
    ),
    listTileTheme: const ListTileThemeData(iconColor: Colores.textoSuave),
  );
}

/// Título de sección (negritas, como "Alimentos congelados" en la tienda).
class TituloSeccion extends StatelessWidget {
  const TituloSeccion(
    this.texto, {
    super.key,
    this.margen = const EdgeInsets.fromLTRB(0, 16, 0, 8),
  });

  final String texto;
  final EdgeInsets margen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margen,
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colores.texto,
        ),
      ),
    );
  }
}

/// Logo de la app: copo de nieve en círculo amarillo + nombre.
class LogoTienda extends StatelessWidget {
  const LogoTienda({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: Colores.amarillo,
          child: Icon(Icons.ac_unit, size: 19, color: Colores.azulOscuro),
        ),
        SizedBox(width: 8),
        Flexible(
          child: Text(
            'Súper Congelados',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }
}
