import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shelf/shelf.dart' as shelf;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart' as shelf_router;

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (context) => AppState(),
      child: const MyApp(),
    ),
  );
}

class AppState extends ChangeNotifier {
  String? _serverUrl;
  String? get serverUrl => _serverUrl;

  final List<String> _receivedFiles = [];
  List<String> get receivedFiles => _receivedFiles;

  String? _receivedClipboard;
  String? get receivedClipboard => _receivedClipboard;

  void setServerUrl(String url) {
    _serverUrl = url;
    notifyListeners();
  }

  void addReceivedFile(String filePath) {
    _receivedFiles.add(filePath);
    notifyListeners();
  }

  void setReceivedClipboard(String content) {
    _receivedClipboard = content;
    notifyListeners();
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    const Color primarySeedColor = Colors.deepPurple;
    final TextTheme appTextTheme = TextTheme(
      displayLarge: GoogleFonts.oswald(
        fontSize: 57,
        fontWeight: FontWeight.bold,
      ),
      titleLarge: GoogleFonts.roboto(fontSize: 22, fontWeight: FontWeight.w500),
      bodyMedium: GoogleFonts.openSans(fontSize: 14),
    );
    final ThemeData lightTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primarySeedColor,
        brightness: Brightness.light,
      ),
      textTheme: appTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: primarySeedColor,
        foregroundColor: Colors.white,
        titleTextStyle: GoogleFonts.oswald(
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: primarySeedColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: GoogleFonts.roboto(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );

    final ThemeData darkTheme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primarySeedColor,
        brightness: Brightness.dark,
      ),
      textTheme: appTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.grey[900],
        foregroundColor: Colors.white,
        titleTextStyle: GoogleFonts.oswald(
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.black,
          backgroundColor: Colors.deepPurple.shade200,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: GoogleFonts.roboto(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
    return MaterialApp(
      title: 'TrivinLin',
      theme: lightTheme,
      darkTheme: darkTheme,
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('TrivinLin')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (kIsWeb ||
              Platform.isWindows ||
              Platform.isLinux ||
              Platform.isMacOS) {
            return const DesktopScreen();
          } else {
            return const MobileScreen();
          }
        },
      ),
    );
  }
}

class DesktopScreen extends StatefulWidget {
  const DesktopScreen({super.key});

  @override
  State<DesktopScreen> createState() => _DesktopScreenState();
}

class _DesktopScreenState extends State<DesktopScreen> {
  HttpServer? _server;
  String? _ipAddress;

  @override
  void initState() {
    super.initState();
    _startServer();
  }

  @override
  void dispose() {
    _server?.close();
    super.dispose();
  }

  Future<void> _startServer() async {
    final app = shelf_router.Router();

    app.post('/upload', (shelf.Request request) async {
      final contentType = request.headers['content-type'];
      if (contentType == null ||
          !contentType.startsWith('multipart/form-data')) {
        return shelf.Response.badRequest(body: 'Invalid content type');
      }

      final boundary = contentType.substring(
        contentType.indexOf('boundary=') + 9,
      );
      final transformer = MimeMultipartTransformer(boundary);
      final parts = await request.read().transform(transformer).toList();

      for (final part in parts) {
        final contentDisposition = part.headers['content-disposition'];
        if (contentDisposition == null) continue;

        final filename = RegExp(
          r'filename="(.*)"'.firstMatch(contentDisposition)?.group(1) ??
              'uploaded_file',
        );

        final filePath = path.join(Directory.current.path, 'uploads', filename);
        await Directory(
          path.join(Directory.current.path, 'uploads'),
        ).create(recursive: true);
        final fileSink = File(filePath).openWrite();
        await part.pipe(fileSink);

        if (mounted) {
          Provider.of<AppState>(
            context,
            listen: false,
          ).addReceivedFile(filePath);
        }
      }
      return shelf.Response.ok('File uploaded successfully');
    });

    app.post('/clipboard', (shelf.Request request) async {
      final content = await request.readAsString();
      if (mounted) {
        Provider.of<AppState>(
          context,
          listen: false,
        ).setReceivedClipboard(content);
      }
      return shelf.Response.ok('Clipboard content received');
    });

    final ip = await NetworkInfo().getWifiIP();
    if (mounted) {
      final server = await shelf_io.serve(app, ip ?? "", 8080);
      setState(() {
        _server = server;
        _ipAddress = ip;
      });
      Provider.of<AppState>(
        context,
        listen: false,
      ).setServerUrl('http://$ip:8080');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (_ipAddress != null)
            QrImageView(
              data: 'http://$_ipAddress:8080',
              version: QrVersions.auto,
              size: 200.0,
            )
          else
            const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text(_ipAddress ?? 'Fetching IP...'),
          const SizedBox(height: 20),
          const Text('Received Files:'),
          ...appState.receivedFiles.map((file) => Text(file)),
          const SizedBox(height: 20),
          const Text('Received Clipboard:'),
          Text(appState.receivedClipboard ?? ''),
        ],
      ),
    );
  }
}

class MobileScreen extends StatefulWidget {
  const MobileScreen({super.key});

  @override
  State<MobileScreen> createState() => _MobileScreenState();
}

class _MobileScreenState extends State<MobileScreen> {
  final MobileScannerController _scannerController = MobileScannerController();

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 200,
            width: 200,
            child: MobileScanner(
              controller: _scannerController,
              onDetect: (capture) {
                final List<Barcode> barcodes = capture.barcodes;
                for (final barcode in barcodes) {
                  appState.setServerUrl(barcode.rawValue!);
                  _scannerController.stop();
                }
              },
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () async {
              if (appState.serverUrl != null) {
                final result = await FilePicker.platform.pickFiles();
                if (result != null) {
                  final file = result.files.single;
                  final request = http.MultipartRequest(
                    'POST',
                    Uri.parse('${appState.serverUrl}/upload'),
                  );
                  request.files.add(
                    await http.MultipartFile.fromPath(
                      'file',
                      file.path!,
                      filename: file.name,
                    ),
                  );
                  await request.send();
                }
              }
            },
            child: const Text('Send File'),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () async {
              if (appState.serverUrl != null) {
                final clipboardData = await Clipboard.getData(
                  Clipboard.kTextPlain,
                );
                if (clipboardData != null) {
                  await http.post(
                    Uri.parse('${appState.serverUrl}/clipboard'),
                    body: clipboardData.text,
                  );
                }
              }
            },
            child: const Text('Send Clipboard'),
          ),
        ],
      ),
    );
  }
}
