import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/note_item.dart';
import '../domain/note_query.dart';

class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  NoteLabel? _labelFilter;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Sổ tay')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Ghi chú'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Tìm ghi chú…',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'Tất cả',
                      selected: _labelFilter == null,
                      onSelected: () => setState(() => _labelFilter = null),
                    ),
                    for (final label in NoteLabel.values) ...[
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: label.label,
                        selected: _labelFilter == label,
                        onSelected: () => setState(() => _labelFilter = label),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: notes.when(
                loading: () => const LoadingView(),
                error: (error, _) => ErrorView(
                  message: 'Không tải được ghi chú: $error',
                  onRetry: () => ref.invalidate(notesProvider),
                ),
                data: (items) {
                  final query = NoteQuery(
                    search: _query,
                    label: _labelFilter,
                  );
                  final filtered = query.apply(items);
                  if (filtered.isEmpty) {
                    if (query.isActive) {
                      return EmptyState(
                        icon: Icons.filter_alt_off_outlined,
                        title: 'Không có ghi chú khớp bộ lọc',
                        message: 'Thử từ khóa khác hoặc chọn nhãn khác.',
                        action: OutlinedButton.icon(
                          onPressed: _clearFilters,
                          icon: const Icon(Icons.filter_alt_off_outlined),
                          label: const Text('Xóa lọc'),
                        ),
                      );
                    }
                    return EmptyState(
                      icon: Icons.sticky_note_2_outlined,
                      title: 'Chưa có ghi chú',
                      message:
                          'Ghi lại việc cần làm, lời nhắc hoặc thông tin quan trọng. '
                          'Ghi chú được lưu offline trong SQLite.',
                      action: FilledButton.icon(
                        onPressed: () => _openEditor(),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Thêm ghi chú'),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final note = filtered[index];
                      return _NoteCard(
                        note: note,
                        onTap: () => _openEditor(existing: note),
                        onTogglePin: () => _togglePinned(note),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _labelFilter = null;
    });
  }

  Future<void> _togglePinned(NoteItem note) async {
    try {
      await ref.read(notesRepositoryProvider).save(
            note.copyWith(
              pinned: !note.pinned,
              updatedAt: DateTime.now(),
            ),
          );
      ref.invalidate(notesProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _openEditor({NoteItem? existing}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(note: existing)),
    );
    ref.invalidate(notesProvider);
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onTogglePin,
  });

  final NoteItem note;
  final VoidCallback onTap;
  final VoidCallback onTogglePin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = note.label;
    final semanticParts = <String>[
      note.title,
      if (label != null) label.label,
      if (note.pinned) 'đã ghim',
      'sửa ghi chú',
    ];
    return SurfaceCard(
      onTap: onTap,
      semanticLabel: semanticParts.join(', '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  note.title,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: note.pinned
                    ? 'Bỏ ghim ghi chú'
                    : 'Ghim ghi chú',
                onPressed: onTogglePin,
                icon: Icon(
                  note.pinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  color: note.pinned
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (note.content.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              note.content,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _formatDate(note.updatedAt),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (label != null) _LabelBadge(label: label),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return 'Cập nhật $hour:$minute $day/$month/${value.year}';
  }
}

class _LabelBadge extends StatelessWidget {
  const _LabelBadge({required this.label});

  final NoteLabel label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: _labelBackground(theme, label),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: _labelForeground(theme, label),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

Color _labelBackground(ThemeData theme, NoteLabel label) {
  switch (label) {
    case NoteLabel.important:
      return theme.colorScheme.errorContainer;
    case NoteLabel.family:
      return theme.colorScheme.secondaryContainer;
    case NoteLabel.work:
      return theme.colorScheme.primaryContainer;
    case NoteLabel.other:
      return theme.colorScheme.surfaceContainerHighest;
  }
}

Color _labelForeground(ThemeData theme, NoteLabel label) {
  switch (label) {
    case NoteLabel.important:
      return theme.colorScheme.onErrorContainer;
    case NoteLabel.family:
      return theme.colorScheme.onSecondaryContainer;
    case NoteLabel.work:
      return theme.colorScheme.onPrimaryContainer;
    case NoteLabel.other:
      return theme.colorScheme.onSurfaceVariant;
  }
}

class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.note});

  final NoteItem? note;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  NoteLabel? _label;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    if (note != null) {
      _titleController.text = note.title;
      _contentController.text = note.content;
      _label = note.label;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.note != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Sửa ghi chú' : 'Ghi chú mới'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Xóa ghi chú',
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Tiêu đề',
                  prefixIcon: Icon(Icons.title_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Vui lòng nhập tiêu đề.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _contentController,
                minLines: 8,
                maxLines: null,
                decoration: const InputDecoration(
                  labelText: 'Nội dung',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Nhãn màu',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _labelChip(context, null, 'Không nhãn'),
                  for (final label in NoteLabel.values)
                    _labelChip(context, label, label.label),
                ],
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Lưu ghi chú'),
        ),
      ),
    );
  }

  Widget _labelChip(BuildContext context, NoteLabel? label, String text) {
    final theme = Theme.of(context);
    final selected = _label == label;
    return ChoiceChip(
      label: Text(text),
      selected: selected,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      avatar: label == null
          ? null
          : Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _labelBackground(theme, label),
                shape: BoxShape.circle,
              ),
            ),
      onSelected: _saving
          ? null
          : (_) => setState(() => _label = label),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final existing = widget.note;
      final note = NoteItem(
        id: existing?.id ?? const Uuid().v4(),
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        eventId: existing?.eventId,
        pinned: existing?.pinned ?? false,
        label: _label,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );
      await ref.read(notesRepositoryProvider).save(note);
      ref.invalidate(notesProvider);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final note = widget.note;
    if (note == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(notesRepositoryProvider).softDelete(note);
      ref.invalidate(notesProvider);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
