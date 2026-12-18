import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../core/material.dart';

class DeviceKey extends StatefulWidget {
  const DeviceKey({required this.onDone, super.key});
  final VoidCallback onDone;

  static const enabled = kReleaseMode && !kIsWeb;
  static const _storage = FlutterSecureStorage();
  static const _name = 'cinevault.tmdb.v3';
  static String value = '';

  static Future<bool> load() async {
    try {
      value = await _storage.read(key: _name) ?? '';
      return value.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  State<DeviceKey> createState() => _DeviceKeyState();
}

class _DeviceKeyState extends State<DeviceKey> {
  final _input = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save({bool remove = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final key = remove ? '' : _input.text.trim();
    try {
      if (remove) {
        await DeviceKey._storage.delete(key: DeviceKey._name);
      } else {
        if (key.isEmpty) {
          _error = 'Enter a TMDB v3 API key.';
          return;
        }
        final response = await http
            .get(
              Uri.https('api.themoviedb.org', '/3/configuration', {
                'api_key': key,
              }),
            )
            .timeout(const Duration(seconds: 10));
        if (response.statusCode != 200) {
          _error = response.statusCode == 401
              ? 'TMDB rejected this key.'
              : 'TMDB is unavailable. Try again.';
          return;
        }
        if (!mounted) return;
        await DeviceKey._storage.write(key: DeviceKey._name, value: key);
      }
      DeviceKey.value = key;
      if (mounted) widget.onDone();
    } catch (_) {
      _error =
          'Could not verify or save the key. Check your connection and retry.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Connect CineVault to TMDB'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Enter your own API key for direct catalogue access. It stays on this device and is sent only to TMDB.',
        ),
        TextButton(
          onPressed: () =>
              launchUrl(Uri.https('www.themoviedb.org', '/settings/api')),
          child: const Text('Get a TMDB key'),
        ),
        TextField(
          controller: _input,
          enabled: !_busy,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'TMDB v3 API key'),
          onSubmitted: (_) => _save(),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      if (DeviceKey.value.isNotEmpty)
        TextButton(
          onPressed: _busy ? null : () => _save(remove: true),
          child: const Text('Remove key'),
        ),
      TextButton(
        onPressed: _busy ? null : widget.onDone,
        child: Text(DeviceKey.value.isEmpty ? 'Use offline' : 'Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : () => _save(),
        child: Text(_busy ? 'Checking…' : 'Connect'),
      ),
    ],
  );
}
