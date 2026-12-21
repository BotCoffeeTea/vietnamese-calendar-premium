import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../events/domain/event_models.dart';
import '../../events/presentation/event_editor_screen.dart';
import '../domain/solar_date.dart';
import 'day_detail_content.dart';

class DayDetailScreen extends ConsumerWidget {
  const DayDetailScreen({super.key, required this.date});

  final SolarDate date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Ngày ${date.display}'),
        actions: [
          IconButton(
            tooltip: 'Thêm sự kiện',
            onPressed: () => _openEditor(context, ref),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: DayDetailContent(
            date: date,
            onAddEvent: () => _openEditor(context, ref),
            onEditEvent: (event) => _openEditor(context, ref, existing: event),
          ),
        ),
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref, {
    AppEvent? existing,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EventEditorScreen(
          event: existing,
          initialDate: date,
        ),
      ),
    );
    if (result == true) {
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
    }
  }
}
