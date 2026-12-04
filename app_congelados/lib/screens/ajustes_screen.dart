import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../services/api_service.dart';

/// Cambiar la URL del backend (se guarda con shared_preferences).
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  late final TextEditingController _url;
  bool _probando = false;
  String? _resultado;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: context.read<Config>().baseUrl);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final config = context.read<Config>();
    await config.cambiarBaseUrl(_url.text);
    if (!mounted) return;
    _url.text = config.baseUrl;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Servidor: ${config.baseUrl}')));
  }

  Future<void> _restablecer() async {
    await context.read<Config>().restablecer();
    if (!mounted) return;
    setState(() => _url.text = baseUrlPorDefecto);
  }

  Future<void> _probar() async {
    setState(() {
      _probando = true;
      _resultado = null;
    });
    try {
      final productos = await ApiService(_url.text.trim()).productos();
      setState(() {
        _ok = true;
        _resultado = 'Conexión correcta: ${productos.length} productos.';
      });
    } on ApiException catch (e) {
      setState(() {
        _ok = false;
        _resultado = e.mensaje;
      });
    } on FormatException {
      setState(() {
        _ok = false;
        _resultado = 'La URL no es válida.';
      });
    } finally {
      if (mounted) setState(() => _probando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL del servidor Django',
              hintText: 'http://10.0.2.2:8000',
              prefixIcon: Icon(Icons.dns_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '• Emulador de Android: http://10.0.2.2:8000\n'
            '• Celular físico: http://<IP de tu PC>:8000 (misma red Wi-Fi)\n'
            '• Navegador / Windows: http://127.0.0.1:8000\n'
            'El servidor debe correr con "runserver 0.0.0.0:8000".',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _guardar,
                icon: const Icon(Icons.save),
                label: const Text('Guardar'),
              ),
              OutlinedButton.icon(
                onPressed: _probando ? null : _probar,
                icon: _probando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_tethering),
                label: const Text('Probar conexión'),
              ),
              TextButton(
                onPressed: _restablecer,
                child: const Text('Restablecer'),
              ),
            ],
          ),
          if (_resultado != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  _ok ? Icons.check_circle : Icons.error,
                  color: _ok
                      ? Colors.green
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(_resultado!)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
