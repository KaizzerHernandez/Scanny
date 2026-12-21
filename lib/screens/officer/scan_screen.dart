import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../models/attendance_model.dart';
import '../../models/event_model.dart';
import '../../services/attendance_service.dart';
import '../../services/event_service.dart';
import '../../services/scanner_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/validators.dart';
import '../../widgets/loading_widget.dart';

/// Officer screen for scanning student IDs live or entering them manually.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  final _eventService = EventService();
  final _attendanceService = AttendanceService();
  final _scannerService = ScannerService();
  final _studentIdCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  CameraController? _cameraCtrl;
  CameraDescription? _cameraDesc;
  bool _cameraReady = false;
  String? _cameraError;
  bool _liveScan = true;
  bool _processingFrame = false;
  bool _submitting = false;
  bool _flashOn = false;

  // Throttle frames and cooldown repeated auto-scans of the same ID.
  DateTime _lastFrame = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastAutoTime = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastAutoId;
  String? _selectedEventId;
  String _scanAction = 'time_in';
  AttendanceRecordResult? _lastResult;

  /// Registers lifecycle observer and initializes the camera on mount.
  @override
  void initState() {
    super.initState();
    // Watch app foreground/background transitions to release/reopen camera.
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  /// Stops camera stream, disposes ML Kit recognizer, and cleans up controllers.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _disposeCamera();
    _scannerService.dispose();
    _studentIdCtrl.dispose();
    super.dispose();
  }

  /// Releases camera when backgrounded and re-initializes it on resume.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pause hardware camera when leaving app; reopen when returning.
    if (state == AppLifecycleState.inactive) {
      _disposeCamera();
      if (mounted) setState(() => _cameraReady = false);
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  /// Stops any active image stream and disposes the CameraController.
  Future<void> _disposeCamera() async {
    final ctrl = _cameraCtrl;
    _cameraCtrl = null;
    if (ctrl == null) return;
    // Stop streaming before disposing to avoid camera plugin errors.
    if (ctrl.value.isStreamingImages) {
      try { await ctrl.stopImageStream(); } catch (_) {}
    }
    await ctrl.dispose();
  }

  /// Initializes the back camera with autofocus and starts live scanning.
  Future<void> _initCamera() async {
    try {
      // Find available cameras and prefer the rear lens.
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _cameraError = 'No camera available on this device.');
        return;
      }

      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      // Use NV21 on Android and BGRA8888 on iOS for ML Kit compatibility.
      final ctrl = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup:
            Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );

      // Initialize camera hardware and enable continuous autofocus.
      await ctrl.initialize();
      try { await ctrl.setFocusMode(FocusMode.auto); } catch (_) {}
      if (!mounted) { await ctrl.dispose(); return; }

      _cameraDesc = back;
      _cameraCtrl = ctrl;
      setState(() { _cameraReady = true; _cameraError = null; });
      // Begin streaming frames immediately if live scan is active.
      if (_liveScan) await _setStreaming(true);
    } catch (_) {
      // Fall back gracefully to manual Student ID entry if camera fails.
      if (mounted) {
        setState(() {
          _cameraReady = false;
          _cameraError = 'Camera unavailable. You can still enter the Student ID manually.';
        });
      }
    }
  }

  /// Starts or stops the camera's live image stream.
  Future<void> _setStreaming(bool enable) async {
    final ctrl = _cameraCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    // Toggle `startImageStream` / `stopImageStream` only when state differs.
    try {
      if (enable && !ctrl.value.isStreamingImages) {
        await ctrl.startImageStream(_onCameraImage);
      } else if (!enable && ctrl.value.isStreamingImages) {
        await ctrl.stopImageStream();
      }
    } catch (_) {}
  }

  /// Toggles continuous live scanning on or off.
  Future<void> _toggleLiveScan() async {
    // Flip live-scan flag and start/stop the camera stream to match.
    setState(() => _liveScan = !_liveScan);
    await _setStreaming(_liveScan);
  }

  /// Toggles the camera torch flash for low-light ID scanning.
  Future<void> _toggleFlash() async {
    final ctrl = _cameraCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    // Switch between torch and off, ignoring devices without flash.
    final next = !_flashOn;
    try {
      await ctrl.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashOn = next);
    } catch (_) {}
  }

  /// Processes live camera frames and auto-submits when a valid Student ID is found.
  Future<void> _onCameraImage(CameraImage image) async {
    // Skip frames while paused, busy, submitting, or within the 450 ms throttle.
    if (!_liveScan || _processingFrame || _submitting || _cameraDesc == null) return;
    final now = DateTime.now();
    if (now.difference(_lastFrame) < const Duration(milliseconds: 450)) return;

    _processingFrame = true;
    _lastFrame = now;
    try {
      // Run on-device OCR on the current camera frame.
      final res = await _scannerService.recognizeStudentIdFromCameraImage(image, _cameraDesc!);
      final id = res?.extractedStudentId;
      if (!mounted || id == null) return;
      // Ignore the same ID if it was already auto-submitted within the last 4 seconds.
      if (_lastAutoId == id && DateTime.now().difference(_lastAutoTime) < const Duration(seconds: 4)) {
        return;
      }

      // Populate text field and auto-submit attendance to Supabase.
      _lastAutoId = id;
      _lastAutoTime = DateTime.now();
      _studentIdCtrl.text = id;
      await _submitAttendance(studentIdOverride: id);
    } catch (_) {
    } finally {
      _processingFrame = false;
    }
  }

  /// Submits attendance via Supabase RPC (used by both auto-scan and manual entry).
  Future<void> _submitAttendance({String? studentIdOverride}) async {
    // Prevent concurrent submissions and ensure an event is selected.
    if (_submitting) return;
    if (_selectedEventId == null) {
      if (studentIdOverride == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an event first.')),
        );
      } else {
        setState(() => _lastResult = const AttendanceRecordResult(
          success: false, code: 'NO_EVENT', message: 'Please select an event first.',
        ));
      }
      return;
    }
    // Validate manual form input when submitted via the manual button.
    if (studentIdOverride == null && !_formKey.currentState!.validate()) return;

    setState(() { _submitting = true; _lastResult = null; });
    try {
      // Re-fetch event from server and call `record_attendance` RPC.
      final event = await _eventService.fetchEventById(_selectedEventId!);
      if (event == null) {
        if (mounted) {
          setState(() => _lastResult = const AttendanceRecordResult(
            success: false, code: 'EVENT_NOT_FOUND', message: 'Event not found.',
          ));
        }
        return;
      }
      final result = await _attendanceService.recordAttendance(
        eventId: event.id,
        studentId: studentIdOverride ?? _studentIdCtrl.text,
        action: _scanAction,
      );
      if (!mounted) return;
      // Show server response banner and clear input on success.
      setState(() => _lastResult = result);
      if (result.success) _studentIdCtrl.clear();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Builds the aspect-ratio-safe camera preview with alignment box and controls.
  Widget _buildCameraPreview() {
    if (!_cameraReady || _cameraCtrl == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            _cameraError ?? 'Initializing camera...',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      );
    }

    final size = _cameraCtrl!.value.previewSize;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: size?.height ?? 720,
              height: size?.width ?? 1280,
              child: CameraPreview(_cameraCtrl!),
            ),
          ),
        ),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                child: const Text(
                  'Align Student ID inside the box',
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 280,
                height: 72,
                decoration: BoxDecoration(
                  border: Border.all(color: _submitting ? AppColors.success : Colors.white, width: 2.5),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: 10,
          left: 10,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _submitting ? Icons.sync : (_liveScan ? Icons.center_focus_strong : Icons.pause_circle_outline),
                  color: _liveScan ? Colors.greenAccent : Colors.white70,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  _submitting ? 'Recording...' : (_liveScan ? 'Live Scan On' : 'Scanner Paused'),
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 10,
          right: 10,
          child: Row(
            children: [
              IconButton.filled(
                onPressed: _toggleFlash,
                style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                icon: Icon(_flashOn ? Icons.flash_on : Icons.flash_off),
                tooltip: 'Toggle Flash',
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: _toggleLiveScan,
                style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                icon: Icon(_liveScan ? Icons.pause : Icons.play_arrow),
                tooltip: _liveScan ? 'Pause Live Scan' : 'Resume Live Scan',
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Builds the event selector, live scanner preview, manual form, and result banner.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Scan Attendance'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: _eventService.watchEvents(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const LoadingWidget(message: 'Loading events...');
          }

          final events = snapshot.data ?? [];
          final openEvents = events.where((e) => e.isAttendanceOpen).toList();
          if (_selectedEventId != null && !events.any((e) => e.id == _selectedEventId)) {
            _selectedEventId = null;
          }
          _selectedEventId ??= openEvents.isNotEmpty ? openEvents.first.id : null;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedEventId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select Event',
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: events.map((e) => DropdownMenuItem(
                        value: e.id,
                        child: Text('${e.title}${e.isAttendanceOpen ? ' (Open)' : ' (Closed)'}',
                            overflow: TextOverflow.ellipsis),
                      )).toList(),
                      onChanged: (v) => setState(() {
                        _selectedEventId = v;
                        _lastResult = null;
                        _lastAutoId = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _scanAction,
                      decoration: const InputDecoration(
                        labelText: 'Mode',
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'time_in', child: Text('Time In')),
                        DropdownMenuItem(value: 'time_out', child: Text('Time Out')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _scanAction = v;
                            _lastResult = null;
                            _lastAutoId = null;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                height: 300,
                decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(16)),
                clipBehavior: Clip.antiAlias,
                child: _buildCameraPreview(),
              ),
              const SizedBox(height: 16),
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _studentIdCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Manual Student ID Entry',
                        hintText: '2024-00000-LQ-0',
                        prefixIcon: Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      validator: Validators.validateStudentId,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _submitting ? null : () => _submitAttendance(),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: _submitting
                          ? const SizedBox(
                              width: 18, height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('Record Attendance Manually'),
                    ),
                  ],
                ),
              ),
              if (_lastResult != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: (_lastResult!.success ? AppColors.success : AppColors.error).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _lastResult!.success ? AppColors.success : AppColors.error),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _lastResult!.message,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _lastResult!.success ? AppColors.success : AppColors.error,
                        ),
                      ),
                      if (_lastResult!.studentName != null) ...[
                        const SizedBox(height: 4),
                        Text('${_lastResult!.studentName} (${_lastResult!.studentId})',
                            style: const TextStyle(color: AppColors.textPrimary)),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
