import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/event_model.dart';
import '../../services/event_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/validators.dart';

/// Form for creating or editing an event and its attendance window.
class EventFormScreen extends StatefulWidget {
  final EventModel? existingEvent;

  const EventFormScreen({super.key, this.existingEvent});

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _eventService = EventService();

  late DateTime _eventDate;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late TimeOfDay _openTime;
  late TimeOfDay _closeTime;
  bool _isSaving = false;

  /// Initializes form fields from `existingEvent` or sensible defaults.
  @override
  void initState() {
    super.initState();
    // Populate fields when editing; otherwise use today's date and default times.
    final existing = widget.existingEvent;
    if (existing != null) {
      _titleController.text = existing.title;
      _locationController.text = existing.location;
      _descriptionController.text = existing.description;
      _eventDate = existing.eventDate;
      _startTime = TimeOfDay.fromDateTime(existing.startTime);
      _endTime = TimeOfDay.fromDateTime(existing.endTime);
      _openTime = TimeOfDay.fromDateTime(existing.attendanceOpenTime);
      _closeTime = TimeOfDay.fromDateTime(existing.attendanceCloseTime);
    } else {
      final now = DateTime.now();
      _eventDate = DateTime(now.year, now.month, now.day);
      _startTime = const TimeOfDay(hour: 8, minute: 0);
      _endTime = const TimeOfDay(hour: 12, minute: 0);
      _openTime = const TimeOfDay(hour: 7, minute: 30);
      _closeTime = const TimeOfDay(hour: 9, minute: 0);
    }
  }

  /// Disposes text controllers when the form screen closes.
  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  /// Combines the selected event date and a TimeOfDay into a local DateTime.
  DateTime _combineDateAndTime(DateTime date, TimeOfDay time) {
    // Merge year/month/day with hour/minute into one DateTime.
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  /// Opens a date picker to choose the event date.
  Future<void> _pickDate() async {
    // Show Material date picker and store selection.
    final picked = await showDatePicker(
      context: context,
      initialDate: _eventDate,
      firstDate: DateTime(2023),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _eventDate = picked);
    }
  }

  /// Opens a time picker and passes the selected time to the caller's setter.
  Future<void> _pickTime(
    TimeOfDay initial,
    ValueChanged<TimeOfDay> onSelected,
  ) async {
    // Show Material time picker and apply result via callback.
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) {
      setState(() => onSelected(picked));
    }
  }

  /// Validates event and attendance window times, then creates or updates the event.
  Future<void> _save() async {
    // Validate required text fields first.
    if (!_formKey.currentState!.validate()) return;

    // Combine chosen date with each start/end/open/close time.
    final start = _combineDateAndTime(_eventDate, _startTime);
    final end = _combineDateAndTime(_eventDate, _endTime);
    final open = _combineDateAndTime(_eventDate, _openTime);
    final close = _combineDateAndTime(_eventDate, _closeTime);

    // Ensure event end time is not earlier than start time.
    if (end.isBefore(start)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Event end time must be after start time.'),
        ),
      );
      return;
    }

    // Ensure attendance closing time is not earlier than opening time.
    if (close.isBefore(open)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Attendance closing time must be after opening time.'),
        ),
      );
      return;
    }

    // Build EventModel and persist via EventService.
    setState(() => _isSaving = true);
    try {
      final model = EventModel(
        id: widget.existingEvent?.id ?? '',
        title: _titleController.text,
        location: _locationController.text,
        description: _descriptionController.text,
        eventDate: _eventDate,
        startTime: start,
        endTime: end,
        attendanceOpenTime: open,
        attendanceCloseTime: close,
      );

      if (widget.existingEvent == null) {
        await _eventService.createEvent(model);
      } else {
        await _eventService.updateEvent(model);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.existingEvent == null ? 'Event created.' : 'Event updated.',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save event: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Builds the event details and date/time picker form.
  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('EEE, MMM d, yyyy');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.existingEvent == null ? 'Create Event' : 'Edit Event'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Event Name',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              validator: (v) => Validators.validateRequired(v, 'Event name'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(
                labelText: 'Location',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              validator: (v) => Validators.validateRequired(v, 'Location'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.border),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('Event Date'),
                    trailing: Text(dateFmt.format(_eventDate)),
                    onTap: _pickDate,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.play_arrow_outlined),
                    title: const Text('Event Start Time'),
                    trailing: Text(_startTime.format(context)),
                    onTap: () => _pickTime(_startTime, (t) => _startTime = t),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.stop_outlined),
                    title: const Text('Event End Time'),
                    trailing: Text(_endTime.format(context)),
                    onTap: () => _pickTime(_endTime, (t) => _endTime = t),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.lock_open_outlined),
                    title: const Text('Attendance Opening Time'),
                    trailing: Text(_openTime.format(context)),
                    onTap: () => _pickTime(_openTime, (t) => _openTime = t),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.lock_outline),
                    title: const Text('Attendance Closing Time'),
                    trailing: Text(_closeTime.format(context)),
                    onTap: () => _pickTime(_closeTime, (t) => _closeTime = t),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _isSaving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: _isSaving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.existingEvent == null
                          ? 'Create Event'
                          : 'Save Changes',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
