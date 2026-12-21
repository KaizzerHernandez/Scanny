import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/attendance_model.dart';
import '../../models/event_model.dart';
import '../../services/attendance_service.dart';
import '../../services/event_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/error_widget.dart';
import '../../widgets/loading_widget.dart';

/// Displays searchable attendance records per event with CSV export.
class AttendanceRecordsScreen extends StatefulWidget {
  const AttendanceRecordsScreen({super.key});

  @override
  State<AttendanceRecordsScreen> createState() =>
      _AttendanceRecordsScreenState();
}

class _AttendanceRecordsScreenState extends State<AttendanceRecordsScreen> {
  final _eventService = EventService();
  final _attendanceService = AttendanceService();
  final _searchController = TextEditingController();

  String? _selectedEventId;
  String _searchQuery = '';
  bool _isExporting = false;

  /// Disposes the search input controller.
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Generates and shares a CSV export for the currently selected event.
  Future<void> _exportCsv(
    EventModel event,
    List<AttendanceModel> records,
  ) async {
    // Disable export button while file is generated and shared.
    setState(() => _isExporting = true);
    try {
      await _attendanceService.exportAttendanceCsv(
        event: event,
        records: records,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  /// Builds the event picker, search filter, record list, and CSV export bar.
  @override
  Widget build(BuildContext context) {
    final timeFmt = DateFormat('MMM d, yyyy • h:mm a');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Attendance Records'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: _eventService.watchEvents(),
        builder: (context, eventSnapshot) {
          if (eventSnapshot.connectionState == ConnectionState.waiting &&
              !eventSnapshot.hasData) {
            return const LoadingWidget(message: 'Loading events...');
          }
          if (eventSnapshot.hasError) {
            return const AppErrorWidget(message: 'Failed to load events.');
          }

          final events = (eventSnapshot.data ?? []).reversed.toList();
          if (events.isEmpty) {
            return const Center(
              child: Text(
                'No events found.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            );
          }

          _selectedEventId ??= events.first.id;
          final selectedEvent = events.firstWhere(
            (e) => e.id == _selectedEventId,
            orElse: () => events.first,
          );
          _selectedEventId = selectedEvent.id;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _selectedEventId,
                      decoration: const InputDecoration(
                        labelText: 'Select Event',
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: events
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.id,
                              child: Text(
                                e.title,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedEventId = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search by Student Name or ID...',
                        prefixIcon: const Icon(Icons.search),
                        border: const OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) =>
                          setState(() => _searchQuery = v.trim().toLowerCase()),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<AttendanceModel>>(
                  stream: _attendanceService
                      .watchEventAttendance(selectedEvent.id),
                  builder: (context, attSnapshot) {
                    if (attSnapshot.connectionState == ConnectionState.waiting &&
                        !attSnapshot.hasData) {
                      return const LoadingWidget(
                        message: 'Loading attendance records...',
                      );
                    }
                    if (attSnapshot.hasError) {
                      return AppErrorWidget(
                        message:
                            'Failed to load attendance records: ${attSnapshot.error}',
                      );
                    }

                    final allRecords = attSnapshot.data ?? [];
                    final filtered = _searchQuery.isEmpty
                        ? allRecords
                        : allRecords.where((r) {
                            final name = (r.studentName ?? '').toLowerCase();
                            final id = r.studentId.toLowerCase();
                            return name.contains(_searchQuery) ||
                                id.contains(_searchQuery);
                          }).toList();

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${filtered.length} record(s)',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: allRecords.isEmpty || _isExporting
                                    ? null
                                    : () => _exportCsv(
                                          selectedEvent,
                                          allRecords,
                                        ),
                                icon: const Icon(Icons.download_outlined),
                                label: Text(
                                  _isExporting ? 'Exporting...' : 'Export CSV',
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: filtered.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No attendance records found.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    4,
                                    16,
                                    16,
                                  ),
                                  itemCount: filtered.length,
                                  itemBuilder: (context, index) {
                                    final record = filtered[index];
                                    return Card(
                                      elevation: 0,
                                      margin: const EdgeInsets.only(bottom: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: ListTile(
                                        leading: const CircleAvatar(
                                          backgroundColor: Color(0xFFDCFCE7),
                                          child: Icon(
                                            Icons.person,
                                            color: AppColors.success,
                                          ),
                                        ),
                                        title: Text(
                                          record.studentName ?? 'Student',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${record.studentId}\nIn: ${timeFmt.format(record.recordedAt)}${record.timeOutAt != null ? '\nOut: ${timeFmt.format(record.timeOutAt!)}' : ''}',
                                        ),
                                        isThreeLine: true,
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
