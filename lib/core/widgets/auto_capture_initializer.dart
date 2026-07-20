import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/services/mpesa_auto_capture_service.dart';

/// A widget that initializes the M-Pesa auto-capture listener
/// on app startup if the user has enabled it.
///
/// Place this near the top of the widget tree (inside ProviderScope)
/// so it runs once on app boot and stays alive.
class AutoCaptureInitializer extends ConsumerStatefulWidget {
  final Widget child;
  const AutoCaptureInitializer({super.key, required this.child});

  @override
  ConsumerState<AutoCaptureInitializer> createState() =>
      _AutoCaptureInitializerState();
}

class _AutoCaptureInitializerState
    extends ConsumerState<AutoCaptureInitializer>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Start listening if auto-capture is enabled
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAutoCapture();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Re-check and restart when app resumes (user may have just
  /// toggled Notification Access in system settings and returned).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _initAutoCapture();
    }
  }

  void _initAutoCapture() {
    final service = ref.read(mpesaAutoCaptureServiceProvider);
    if (service.isEnabled) {
      service.startListening();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
