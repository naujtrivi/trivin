
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart' as shelf_router;
import 'package:path/path.dart' as p;
import 'package:mime/mime.dart';
import 'package:network_info_plus/network_info_plus.dart';

import 'main.dart';

class DesktopScreen extends StatefulWidget {
  const DesktopScreen({super.key});

  @override
  State<DesktopScreen> createState() => _DesktopScreenState();
}

class _DesktopScreenState extends State<DesktopScreen> {
  HttpServer? _server;
  String? _serverUrl;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _startServer();
    }
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  Future<void> _startServer() async {
    final app = shelf_router.Router();

    app.post('/clipboard', (Request request) async {
      final content = await request.readAsString();
      if (!mounted) return Response.internalServerError();
      Provider.of<AppState>(context, listen: false).addClipboardHistory(content);
      return Response.ok('Clipboard content received');
    });

    app.post('/upload', (Request request) async {
      final contentType = request.headers['content-type'];
      if (contentType != null && contentType.contains('multipart/form-data')) {
        final boundary = RegExp(r'boundary="([^"]+)"').firstMatch(contentType)!.group(1)!;
        final parts = MimeMultipartTransformer(boundary).bind(request.read());

        await for (final part in parts) {
          final contentDisposition = part.headers['content-disposition']!;
          final filename = RegExp(r'filename="([^"]+)"|').firstMatch(contentDisposition)!.group(1)!;

          final uploadDir = Directory('uploads');
          if (!await uploadDir.exists()) {
            await uploadDir.create();
          }

          final filePath = p.join(uploadDir.path, filename);
          final file = File(filePath);
          await part.pipe(file.openWrite());
          if (!mounted) return Response.internalServerError();
          Provider.of<AppState>(context, listen: false).addReceivedFile(filename);
        }
      }
      return Response.ok('File received');
    });

    final networkInfo = NetworkInfo();
    final ip = await networkInfo.getWifiIP();
    const port = 8080;

    if (ip != null) {
      final server = await io.serve(app.call, ip, port);
      if (!mounted) return;
      setState(() {
        _server = server;
        _serverUrl = 'http://$ip:$port';
        Provider.of<AppState>(context, listen: false).setServerUrl(_serverUrl!);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);

    if (kIsWeb) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.desktop_windows, size: 80, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 20),
              Text(
                'Desktop Features Unavailable on Web',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              const Text(
                'File sharing and clipboard history are available on the native desktop app.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
      body: Row(
        children: [
          Expanded(
            flex: 2,
            child: Container(
              color: Theme.of(context).colorScheme.surfaceContainer,
              padding: const EdgeInsets.all(40.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Scan to Connect',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                  ),
                  const SizedBox(height: 20),
                  if (_serverUrl != null)
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withAlpha(128),
                            blurRadius: 30,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: QrImageView(
                        data: _serverUrl!,
                        version: QrVersions.auto,
                        size: 250,
                        gapless: false,
                        embeddedImage: const AssetImage('assets/images/logo.png'),
                        embeddedImageStyle: const QrEmbeddedImageStyle(
                          size: Size(60, 60),
                        ),
                      ),
                    )
                  else
                    const CircularProgressIndicator(),
                  const SizedBox(height: 20),
                  if (_serverUrl != null)
                    SelectableText(
                      _serverUrl!,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'History',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface),
                  ),
                  const SizedBox(height: 24),
                  _buildHistorySection(
                    context,
                    title: 'Clipboard',
                    icon: Icons.content_paste,
                    history: appState.clipboardHistory,
                  ),
                  const SizedBox(height: 32),
                  _buildHistorySection(
                    context,
                    title: 'Received Files',
                    icon: Icons.insert_drive_file,
                    history: appState.receivedFiles,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    {required String title, required IconData icon, required List<String> history}
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 28),
            const SizedBox(width: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          height: 200,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: history.isEmpty
              ? Center(
                  child: Text(
                    'No items yet',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                )
              : ListView.builder(
                  itemCount: history.length,
                  itemBuilder: (context, index) {
                    return ListTile(
                      leading: Icon(icon, color: Theme.of(context).colorScheme.secondary),
                      title: Text(
                        history[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      dense: true,
                    );
                  },
                ),
        ),
      ],
    );
  }
}
