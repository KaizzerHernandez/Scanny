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

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  final _eventService = EventService();
  final _attendanceService = AttendanceService();
  final _scannerService = ScannerService();
  final _studentIdController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  CameraController? _cameraController;
  bool _cameraInitialized = false;
  String? _cameraError;
  bool _isScanning = false;
  bool _isSubmitting = false;

  String? _selectedEventId;
  AttendanceRecordResult? _lastResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _scannerService.dispose();
    _studentIdController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      controller.dispose();
      _cameraController = null;
      if (mounted) setState(() => _cameraInitialized = false);
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _cameraError = 'No camera available on this device.');
        }
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _cameraInitialized = true;
        _cameraError = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _cameraError =
              'Camera unavailable. You can still enter the Student ID manually.';
          _cameraInitialized = false;
        });
      }
    }
  }

  Future<void> _captureAndRecognize() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || _isScanning) {
      return;
    }

    setState(() {
      _isScanning = true;
      _lastResult = null;
    });

    try {
      final image = await controller.takePicture();
      final result = await _scannerService.recognizeStudentIdFromFile(image.path);

      if (!mounted) return;
      if (result.extractedStudentId != null) {
        _studentIdController.text = result.extractedStudentId!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Recognized ID: ${result.extractedStudentId}. Review and submit.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to recognize Student ID. Please enter it manually.',
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to recognize Student ID. Please enter it manually.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _submitAttendance() async {
    if (_selectedEventId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an event first.')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _lastResult = null;
    });

    try {
      final freshEvent = await _eventService.fetchEventById(_selectedEventId!);
      if (freshEvent == null) {
        if (!mounted) return;
        setState(() {
          _lastResult = const AttendanceRecordResult(
            success: false,
            code: 'EVENT_NOT_FOUND',
            message: 'Event not found.',
          );
        });
        return;
      }

      final result = await _attendanceService.recordAttendance(
        eventId: freshEvent.id,
        studentId: _studentIdController.text,
      );

      if (!mounted) return;
      setState(() => _lastResult = result);
      if (result.success) {
        _studentIdController.clear();
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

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
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingWidget(message: 'Loading events...');
          }

          final allEvents = snapshot.data ?? [];
          final openEvents = allEvents.where((e) => e.isAttendanceOpen).toList();

          if (_selectedEventId != null &&
              !allEvents.any((e) => e.id == _selectedEventId)) {
            _selectedEventId = null;
          }
          if (_selectedEventId == null && openEvents.isNotEmpty) {
            _selectedEventId = openEvents.first.id;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedEventId,
                decoration: const InputDecoration(
                  labelText: 'Select Event',
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: allEvents.map((e) {
                  final suffix = e.isAttendanceOpen ? ' (Open)' : ' (Closed)';
                  return DropdownMenuItem(
                    value: e.id,
                    child: Text(
                      '${e.title}$suffix',
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedEventId = value;
                    _lastResult = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              Container(
                height: 320,
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: _cameraInitialized && _cameraController != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRect(
                            child: FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: _cameraController!
                                        .value.previewSize?.height ??
                                    720,
                                height: _cameraController!
                                        .value.previewSize?.width ??
                                    1280,
                                child: CameraPreview(_cameraController!),
                              ),
                            ),
                          ),
                          Center(
                            child: Container(
                              width: 260,
                              height: 90,
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.white70,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 12,
                            left: 16,
                            right: 16,
                            child: FilledButton.icon(
                              onPressed:
                                  _isScanning ? null : _captureAndRecognize,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                              ),
                              icon: _isScanning
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.camera_alt_outlined),
                              label: Text(
                                _isScanning
                                    ? 'Recognizing ID...'
                                    : 'Scan Student ID',
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            _cameraError ?? 'Initializing camera...',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _studentIdController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Student ID (Review or Enter Manually)',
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
                      onPressed: _isSubmitting ? null : _submitAttendance,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('Record Attendance'),
                    ),
                  ],
                ),
              ),
              if (_lastResult != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: (_lastResult!.success
                            ? AppColors.success
                            : AppColors.error)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _lastResult!.success
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _lastResult!.message,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _lastResult!.success
                              ? AppColors.success
                              : AppColors.error,
                        ),
                      ),
                      if (_lastResult!.studentName != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${_lastResult!.studentName} (${_lastResult!.studentId})',
                          style: const TextStyle(color: AppColors.textPrimary),
                        ),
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
