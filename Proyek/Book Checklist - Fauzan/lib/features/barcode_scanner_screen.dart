import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/media_catalog_service.dart';

/// Scans a book's ISBN barcode and pops it.
///
/// The camera permission is requested by the scanner only when this screen
/// opens, never at app start.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final isbn = MediaCatalogService.normalizeIsbn(barcode.rawValue ?? '');
      if (isbn == null) continue;
      _handled = true;
      Navigator.of(context).pop(isbn);
      return;
    }
  }

  /// Asks for the camera again. If the user denied it permanently, the
  /// system shows no prompt and the error stays, with instructions.
  Future<void> _retry() async {
    try {
      await _controller.stop();
      await _controller.start();
    } catch (_) {
      // The error is shown by the scanner's errorBuilder.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan book ISBN')),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: (context, error) => ScannerErrorView(
            errorCode: error.errorCode,
            onRetry: _retry,
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: .7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Point the camera at the barcode on the back of the book.',
                    style: TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// What the scanner shows when the camera cannot be used.
class ScannerErrorView extends StatelessWidget {
  const ScannerErrorView({
    super.key,
    required this.errorCode,
    required this.onRetry,
    required this.onClose,
  });

  final MobileScannerErrorCode errorCode;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final denied = errorCode == MobileScannerErrorCode.permissionDenied;
    final unsupported = errorCode == MobileScannerErrorCode.unsupported;
    final (title, message) = denied
        ? (
            'Camera access is off',
            'MyShelf needs the camera only to read the ISBN barcode. Tap '
                '"Try again" to allow it. If no prompt appears, you denied it '
                'earlier: open the system Settings → Apps → MyShelf → '
                'Permissions (Android) or Settings → MyShelf (iOS), turn on '
                'Camera, then come back. You can also type the ISBN or title '
                'by hand.',
          )
        : unsupported
        ? (
            'Scanning is not available',
            'This device cannot scan barcodes. Type the ISBN or title by '
                'hand instead.',
          )
        : (
            'The camera could not start',
            'Close other apps that use the camera and try again, or type the '
                'ISBN or title by hand.',
          );
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                denied ? Icons.no_photography_outlined : Icons.error_outline,
                color: Colors.white,
                size: 44,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (!unsupported)
                    FilledButton(
                      onPressed: onRetry,
                      child: const Text('Try again'),
                    ),
                  OutlinedButton(
                    onPressed: onClose,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Enter manually'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
