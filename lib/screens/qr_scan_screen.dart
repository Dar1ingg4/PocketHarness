import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../qr_payload.dart';
import '../theme.dart';

/// Camera scanner for the pairing QR code shown on the PC (`/pair` page).
/// Pops with a [PairPayload] as soon as a PocketHarness QR is recognised.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  late final MobileScannerController _controller;
  bool _handled = false;
  String? _hint;
  DateTime _lastRejected = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null || raw.trim().isEmpty) continue;
      final payload = parsePairPayload(raw);
      if (payload == null) {
        final now = DateTime.now();
        if (now.difference(_lastRejected) > const Duration(milliseconds: 1500)) {
          _lastRejected = now;
          if (mounted) setState(() => _hint = 'This is not a PocketHarness pairing QR code');
        }
        continue;
      }
      _handled = true;
      try {
        _controller.stop();
      } catch (_) {}
      if (mounted) Navigator.of(context).pop(payload);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Scan pairing QR'),
        actions: [
          IconButton(
            tooltip: tr(context, 'Torch'),
            icon: const Icon(Icons.flashlight_on_outlined),
            onPressed: () => _controller.toggleTorch(),
          ),
          IconButton(
            tooltip: tr(context, 'Switch camera'),
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) {
              final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(denied ? Icons.no_photography_outlined : Icons.error_outline_rounded,
                          size: 40, color: BColor.amber),
                      const SizedBox(height: 12),
                      Text(
                        denied
                            ? 'Camera permission is needed to scan the QR code. Allow the camera in Android settings, or type the PC address manually.'
                            : 'The camera is not available on this device. Type the PC address manually.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Enter address manually'),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: BColor.accent, width: 2.5),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 28,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.66),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _hint ?? 'Point the camera at the QR code on the PC pairing page (http://127.0.0.1:8787/pair)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: _hint != null ? BColor.amber : BColor.dim,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
