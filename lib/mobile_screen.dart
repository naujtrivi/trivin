
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';

import 'main.dart';

class MobileScreen extends StatefulWidget {
  const MobileScreen({super.key});

  @override
  State<MobileScreen> createState() => _MobileScreenState();
}

class _MobileScreenState extends State<MobileScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _isTorchOn = false;
  CameraFacing _cameraFacing = CameraFacing.back;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _sendClipboard(String serverUrl) async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    if (clipboardData?.text != null) {
      try {
        await http.post(
          Uri.parse('$serverUrl/clipboard'),
          headers: {'Content-Type': 'text/plain'},
          body: clipboardData!.text!,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Clipboard sent!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error sending clipboard: $e')),
          );
        }
      }
    }
  }

  Future<void> _sendFile(String serverUrl) async {
    if (await Permission.storage.request().isGranted) {
      final result = await FilePicker.platform.pickFiles();
      if (result != null) {
        final file = File(result.files.single.path!);
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('$serverUrl/upload'),
        );
        request.files.add(await http.MultipartFile.fromPath(
          'file',
          file.path,
          filename: result.files.single.name,
        ));
        try {
          await request.send();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('File sent!')),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error sending file: $e')),
            );
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppState>(context);
    final serverUrl = appState.serverUrl;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trivin - Connect'),
        elevation: serverUrl.isNotEmpty ? 4 : 0,
        backgroundColor: serverUrl.isNotEmpty
            ? Theme.of(context).colorScheme.surface
            : Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              final String? code = capture.barcodes.first.rawValue;
              if (code != null && serverUrl.isEmpty) {
                Provider.of<AppState>(context, listen: false).setServerUrl(code);
                HapticFeedback.heavyImpact();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Connected to: $code'),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
          ),
          // Scanner overlay
          if (serverUrl.isEmpty)
            _buildScannerOverlay(context),

          // Connected bottom sheet
          if (serverUrl.isNotEmpty)
            _buildConnectedSheet(context, serverUrl),
        ],
      ),
    );
  }

  Widget _buildScannerOverlay(BuildContext context) {
    return Stack(
      children: [
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            Colors.black.withAlpha(128),
            BlendMode.srcOut,
          ),
          child: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  color: Colors.black,
                  backgroundBlendMode: BlendMode.dstOut,
                ),
              ),
              Center(
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Controls and text
        SafeArea(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: () {
                      _scannerController.toggleTorch();
                      setState(() {
                        _isTorchOn = !_isTorchOn;
                      });
                    },
                    icon: Icon(
                      _isTorchOn ? Icons.flash_on : Icons.flash_off,
                      color: _isTorchOn ? Colors.yellow : Colors.white,
                    ),
                    iconSize: 32,
                  ),
                  IconButton(
                    onPressed: () {
                      _scannerController.switchCamera();
                      setState(() {
                        _cameraFacing = _cameraFacing == CameraFacing.back
                            ? CameraFacing.front
                            : CameraFacing.back;
                      });
                    },
                    icon: Icon(
                      _cameraFacing == CameraFacing.front
                          ? Icons.camera_front
                          : Icons.camera_rear,
                      color: Colors.white,
                    ),
                    iconSize: 32,
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              const Spacer(),
              const Text(
                'Scan QR Code on Desktop',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(height: 100),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConnectedSheet(BuildContext context, String serverUrl) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(28),
            topRight: Radius.circular(28),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(25),
              blurRadius: 20,
              spreadRadius: 5,
            )
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              color: Theme.of(context).colorScheme.primary,
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              'Connected!',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              serverUrl,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionButton(
                  context,
                  icon: Icons.upload_file_rounded,
                  label: 'Send File',
                  onPressed: () => _sendFile(serverUrl),
                ),
                _buildActionButton(
                  context,
                  icon: Icons.content_paste_go_rounded,
                  label: 'Send Clipboard',
                  onPressed: () => _sendClipboard(serverUrl),
                ),
              ],
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Scan Again'),
              onPressed: () {
                Provider.of<AppState>(context, listen: false).setServerUrl('');
              },
            )
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context,
    {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            shape: const CircleBorder(),
            padding: const EdgeInsets.all(24),
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
          child: Icon(icon, size: 36),
        ),
        const SizedBox(height: 12),
        Text(label, style: Theme.of(context).textTheme.labelLarge),
      ],
    );
  }
}
