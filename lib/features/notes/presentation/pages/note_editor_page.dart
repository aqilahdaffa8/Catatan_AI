import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/utils/tag_parser.dart';
import '../../domain/entities/note.dart';
import '../bloc/note_bloc.dart';
import '../bloc/note_event.dart';
import '../widgets/ai_assistant_modal.dart';

class NoteEditorPage extends StatefulWidget {
  final Note? note;
  final Map<String, String>? importedData;
  final Duration autoSaveDelay;

  const NoteEditorPage({
    super.key,
    this.note,
    this.importedData,
    this.autoSaveDelay = const Duration(milliseconds: 1200),
  });

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage>
    with WidgetsBindingObserver {
  late final String _noteId;
  late final DateTime _createdAt;
  late TextEditingController _titleController;
  late TextEditingController _contentController;
  late TextEditingController _tagsController;
  late String _initialTitle;
  late String _initialContent;
  late String _initialTags;
  late bool _initialPinned;
  bool _isPinned = false;
  bool _autoSaved = false;
  Note? _savedNote;
  Timer? _autoSaveTimer;

  /// Menjadi true setelah user memilih keluar/simpan, agar PopScope
  /// mengizinkan navigasi pop berikutnya.
  bool _canPop = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final now = DateTime.now();
    _noteId = widget.note?.id ?? const Uuid().v4();
    _createdAt = widget.note?.createdAt ?? now;
    _savedNote = widget.note;

    // Gunakan data dari note yang ada, atau dari file yang diimpor, atau buat baru
    final initialTitle = widget.note?.title ?? widget.importedData?['title'] ?? '';
    final initialContent = widget.note?.content ?? widget.importedData?['content'] ?? '';
    final initialTags = widget.note?.tags.join(', ') ?? '';

    _titleController = TextEditingController(text: initialTitle);
    _contentController = TextEditingController(text: initialContent);
    _tagsController = TextEditingController(text: initialTags);
    _isPinned = widget.note?.isPinned ?? false;

    _initialTitle = initialTitle;
    _initialContent = initialContent;
    _initialTags = initialTags;
    _initialPinned = _isPinned;

    _titleController.addListener(_scheduleAutoSave);
    _contentController.addListener(_scheduleAutoSave);
    _tagsController.addListener(_scheduleAutoSave);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _titleController.removeListener(_scheduleAutoSave);
    _contentController.removeListener(_scheduleAutoSave);
    _tagsController.removeListener(_scheduleAutoSave);
    _titleController.dispose();
    _contentController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _autoSave();
    }
  }

  bool get _hasUnsavedChanges =>
      _titleController.text.trim() != _initialTitle.trim() ||
      _contentController.text.trim() != _initialContent.trim() ||
      _tagsController.text.trim() != _initialTags.trim() ||
      _isPinned != _initialPinned;

  bool get _isEmptyNote =>
      _titleController.text.trim().isEmpty &&
      _contentController.text.trim().isEmpty;

  void _scheduleAutoSave() {
    if (!mounted) return;
    _autoSaveTimer?.cancel();
    if (!_hasUnsavedChanges || _isEmptyNote) return;
    _autoSaveTimer = Timer(widget.autoSaveDelay, _autoSave);
  }

  void _autoSave() {
    _autoSaveTimer?.cancel();
    if (!mounted || !_hasUnsavedChanges || _isEmptyNote) return;

    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final tags = parseTags(_tagsController.text.trim());
    final note = Note(
      id: _noteId,
      title: title,
      content: content,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      tags: tags,
      isPinned: _isPinned,
    );

    context.read<NoteBloc>().add(SaveNoteEvent(note, silent: true));
    _savedNote = note;
    _initialTitle = title;
    _initialContent = content;
    _initialTags = _tagsController.text.trim();
    _initialPinned = _isPinned;
    setState(() => _autoSaved = true);
  }

  void _popAfterFrame() {
    if (!mounted) return;
    setState(() => _canPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<_LeaveAction?> _confirmLeave() {
    return showDialog<_LeaveAction>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan perubahan?'),
        content: const Text('Perubahan pada catatan ini belum disimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, _LeaveAction.discard),
            child: const Text('Buang'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _LeaveAction.save),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _handlePop() async {
    if (!_hasUnsavedChanges) {
      _popAfterFrame();
      return;
    }

    final action = await _confirmLeave();
    if (!mounted || action == null) return;

    if (action == _LeaveAction.save) {
      _saveNote();
    } else {
      _popAfterFrame();
    }
  }

  void _saveNote() {
    _autoSaveTimer?.cancel();
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final tagsString = _tagsController.text.trim();

    // Jangan buat catatan baru jika judul & isi sama-sama kosong.
    // Untuk catatan yang sudah ada, tetap boleh disimpan kosong (mis. dikosongkan).
    if (_savedNote == null && title.isEmpty && content.isEmpty) {
      _popAfterFrame();
      return;
    }

    final tags = parseTags(tagsString);

    final newNote = Note(
      id: _noteId,
      title: title,
      content: content,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      tags: tags,
      isPinned: _isPinned,
    );

    _savedNote = newNote;
    context.read<NoteBloc>().add(SaveNoteEvent(newNote));
    _popAfterFrame();
  }

  void _openAiAssistant() {
    if (_contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tulis beberapa kalimat terlebih dahulu agar AI bisa bekerja!')),
      );
      return;
    }

    // Selalu mulai dari state AI yang bersih agar hasil dari catatan
    // sebelumnya tidak ikut tampil di modal ini.
    context.read<NoteBloc>().add(ResetAiStateEvent());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AiAssistantModal(
        currentContent: _contentController.text,
        onApplyResult: _applyAiResult,
      ),
    );
  }

  void _applyAiResult(String result, AiApplyMode mode) {
    final previous = _contentController.text;
    switch (mode) {
      case AiApplyMode.title:
        _titleController.text = result;
      case AiApplyMode.append:
        _contentController.text = '${previous.trimRight()}\n\n$result';
      case AiApplyMode.replace:
        _contentController.text = result;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Isi catatan diganti.'),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Urungkan',
              onPressed: () {
                if (mounted) _contentController.text = previous;
              },
            ),
          ),
        );
    }
  }

  /// Membuat Note dari isi editor saat ini, sehingga export/share
  /// selalu memakai data terbaru meskipun catatan belum disimpan.
  Note? _buildNoteFromEditor() {
    final existing = _savedNote;
    if (existing == null) return null;

    final tagsString = _tagsController.text.trim();
    final tags = parseTags(tagsString);

    return existing.copyWith(
      title: _titleController.text.trim(),
      content: _contentController.text.trim(),
      tags: tags,
      isPinned: _isPinned,
      updatedAt: DateTime.now(),
    );
  }

  void _showExportOptions() {
    final note = _buildNoteFromEditor();
    if (note == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Simpan catatan terlebih dahulu sebelum melakukan ekspor file.')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('Export sebagai PDF'),
              subtitle: const Text('Simpan file PDF berformat rapi ke penyimpanan lokal'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<NoteBloc>().add(ExportFileEvent(note, isPdf: true));
              },
            ),
            ListTile(
              leading: const Icon(Icons.description),
              title: const Text('Export sebagai TXT'),
              subtitle: const Text('Simpan teks polos dengan metadata ke penyimpanan lokal'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<NoteBloc>().add(ExportFileEvent(note, isPdf: false));
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handlePop();
      },
      child: Scaffold(
        appBar: AppBar(
        title: Text(widget.note == null ? 'Catatan Baru' : 'Edit Catatan'),
        actions: [
          // Tombol Pin
          IconButton(
            icon: Icon(_isPinned ? Icons.push_pin : Icons.push_pin_outlined),
            color: _isPinned ? theme.colorScheme.primary : null,
            tooltip: _isPinned ? 'Lepas Pin' : 'Pin Catatan',
            onPressed: () {
              setState(() => _isPinned = !_isPinned);
              _scheduleAutoSave();
            },
          ),
          // Tombol Export (Muncul jika catatan sudah pernah disimpan)
          if (_savedNote != null)
            IconButton(
              icon: const Icon(Icons.file_download_outlined),
              tooltip: 'Export File (PDF/TXT)',
              onPressed: _showExportOptions,
            ),
          // Tombol Simpan
          IconButton(
            icon: const Icon(Icons.check),
            color: theme.colorScheme.primary,
            tooltip: 'Simpan',
            onPressed: _saveNote,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Area Form Editor
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Input Judul
                  TextField(
                    controller: _titleController,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      hintText: 'Judul Catatan...',
                      border: InputBorder.none,
                    ),
                    maxLines: null,
                  ),
                  const SizedBox(height: 8),

                  // Input Tags (Comma Separated)
                  TextField(
                    controller: _tagsController,
                    style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary),
                    decoration: InputDecoration(
                      hintText: '#tag1, #tag2, #ide (pisahkan dengan koma)',
                      hintStyle: TextStyle(color: theme.disabledColor),
                      border: InputBorder.none,
                      isDense: true,
                      prefixIcon: const Icon(Icons.tag, size: 16),
                      prefixIconConstraints: const BoxConstraints(minWidth: 24, maxHeight: 24),
                    ),
                  ),
                  const Divider(height: 24),

                  // Input Isi Catatan
                  TextField(
                    controller: _contentController,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                    decoration: const InputDecoration(
                      hintText: 'Mulai mengetik catatan atau ketuk ikon AI di bawah untuk bantuan...',
                      border: InputBorder.none,
                    ),
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                  ),
                ],
              ),
            ),
          ),

          // Bottom Bar AI Assistant
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceVariant.withOpacity(0.4),
              border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
            ),
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Tombol Pemicu AI
                  FilledButton.tonalIcon(
                    onPressed: _openAiAssistant,
                    icon: const Icon(Icons.auto_awesome, size: 18),
                    label: const Text('Gemini AI Assistant'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _contentController,
                        builder: (context, value, child) => Text(
                          '${value.text.length} karakter',
                          style: theme.textTheme.labelSmall?.copyWith(color: theme.disabledColor),
                        ),
                      ),
                      if (_autoSaved)
                        Text(
                          'Tersimpan otomatis',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontSize: 10,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

enum _LeaveAction { save, discard }