import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/utils/note_content_codec.dart';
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
  late final TextEditingController _titleController;
  late final TextEditingController _tagsController;
  late final QuillController _quillController;
  final FocusNode _editorFocusNode = FocusNode();
  final ScrollController _editorScrollController = ScrollController();

  late String _initialTitle;
  late String _initialContentDelta;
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

    final document = documentFromNoteContent(
      plainText: initialContent,
      contentDelta: widget.note?.contentDelta ?? widget.importedData?['contentDelta'],
    );
    _quillController = QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
    );

    _titleController = TextEditingController(text: initialTitle);
    _tagsController = TextEditingController(text: initialTags);
    _isPinned = widget.note?.isPinned ?? false;

    _initialTitle = initialTitle;
    _initialContentDelta = encodeDocumentDelta(_quillController.document);
    _initialTags = initialTags;
    _initialPinned = _isPinned;

    _titleController.addListener(_scheduleAutoSave);
    _tagsController.addListener(_scheduleAutoSave);
    _quillController.addListener(_onEditorChanged);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _titleController.removeListener(_scheduleAutoSave);
    _tagsController.removeListener(_scheduleAutoSave);
    _quillController.removeListener(_onEditorChanged);
    _titleController.dispose();
    _tagsController.dispose();
    _quillController.dispose();
    _editorFocusNode.dispose();
    _editorScrollController.dispose();
    super.dispose();
  }

  void _onEditorChanged() {
    if (mounted) setState(() {});
    _scheduleAutoSave();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _autoSave();
    }
  }

  String get _currentPlainContent => extractPlainText(_quillController.document);
  String get _currentContentDelta => encodeDocumentDelta(_quillController.document);

  bool get _hasUnsavedChanges =>
      _titleController.text.trim() != _initialTitle.trim() ||
      _currentContentDelta != _initialContentDelta ||
      _tagsController.text.trim() != _initialTags.trim() ||
      _isPinned != _initialPinned;

  bool get _isEmptyNote =>
      _titleController.text.trim().isEmpty &&
      _currentPlainContent.trim().isEmpty;

  Note _buildCurrentNote() {
    final title = _titleController.text.trim();
    final content = _currentPlainContent;
    final contentDelta = _currentContentDelta;
    final tags = parseTags(_tagsController.text.trim());
    return Note(
      id: _noteId,
      title: title,
      content: content,
      contentDelta: contentDelta,
      createdAt: _createdAt,
      updatedAt: DateTime.now(),
      tags: tags,
      isPinned: _isPinned,
    );
  }

  void _scheduleAutoSave() {
    if (!mounted) return;
    _autoSaveTimer?.cancel();
    if (!_hasUnsavedChanges || _isEmptyNote) return;
    _autoSaveTimer = Timer(widget.autoSaveDelay, _autoSave);
  }

  void _autoSave() {
    _autoSaveTimer?.cancel();
    if (!mounted || !_hasUnsavedChanges || _isEmptyNote) return;

    final note = _buildCurrentNote();
    context.read<NoteBloc>().add(SaveNoteEvent(note, silent: true));
    _savedNote = note;
    _initialTitle = note.title;
    _initialContentDelta = note.contentDelta ?? '';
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
    final note = _buildCurrentNote();

    // Jangan buat catatan baru jika judul & isi sama-sama kosong.
    // Untuk catatan yang sudah ada, tetap boleh disimpan kosong (mis. dikosongkan).
    if (_savedNote == null && note.title.isEmpty && note.content.trim().isEmpty) {
      _popAfterFrame();
      return;
    }

    _savedNote = note;
    _initialTitle = note.title;
    _initialContentDelta = note.contentDelta ?? '';
    _initialTags = _tagsController.text.trim();
    _initialPinned = _isPinned;
    context.read<NoteBloc>().add(SaveNoteEvent(note));
    _popAfterFrame();
  }

  void _openAiAssistant() {
    final plainText = _currentPlainContent;
    if (plainText.trim().isEmpty) {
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
        currentContent: plainText,
        onApplyResult: _applyAiResult,
      ),
    );
  }

  void _replaceEditorText(String text) {
    final length = (_quillController.document.length - 1).clamp(0, 1 << 30);
    _quillController.replaceText(
      0,
      length,
      text,
      TextSelection.collapsed(offset: text.length),
    );
  }

  void _applyAiResult(String result, AiApplyMode mode) {
    final previous = _currentPlainContent;
    switch (mode) {
      case AiApplyMode.title:
        _titleController.text = result;
      case AiApplyMode.append:
        final endOffset = (_quillController.document.length - 1).clamp(0, 1 << 30);
        final prefix = previous.trimRight().isEmpty ? '' : '\n\n';
        _quillController.replaceText(
          endOffset,
          0,
          '$prefix$result',
          TextSelection.collapsed(offset: endOffset + prefix.length + result.length),
        );
      case AiApplyMode.replace:
        _replaceEditorText(result);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Isi catatan diganti.'),
            showCloseIcon: true,
            action: SnackBarAction(
              label: 'Urungkan',
              onPressed: () {
                if (mounted) _quillController.undo();
              },
            ),
          ),
        );
    }
  }

  /// Membuat Note dari isi editor saat ini, sehingga export/share
  /// selalu memakai data terbaru meskipun catatan belum disimpan.
  Note? _buildNoteFromEditor() {
    if (_savedNote == null) return null;
    return _buildCurrentNote();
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

  // --- TOOLBAR HELPERS ---

  Style get _activeStyle => _quillController.getSelectionStyle();

  int get _currentSizeIndex =>
      fontSizeLevelIndex(_activeStyle.attributes[Attribute.size.key]?.value);

  bool _isInlineActive(Attribute attr) =>
      _activeStyle.attributes.containsKey(attr.key);

  bool _isListActive(String listValue) =>
      _activeStyle.attributes[Attribute.list.key]?.value == listValue;

  void _toggleAttribute(Attribute attr, bool isActive) {
    _quillController.formatSelection(isActive ? Attribute.clone(attr, null) : attr);
    _editorFocusNode.requestFocus();
  }

  void _toggleList(Attribute attr, String listValue) {
    _toggleAttribute(attr, _isListActive(listValue));
  }

  void _stepFontSize(int delta) {
    final nextIndex = (_currentSizeIndex + delta).clamp(0, noteFontSizeLevels.length - 1);
    final nextSize = noteFontSizeLevels[nextIndex];
    final attr = nextSize == null
        ? Attribute.clone(Attribute.size, null)
        : SizeAttribute(nextSize);
    _quillController.formatSelection(attr);
    _editorFocusNode.requestFocus();
  }

  Widget _buildFormatToolbar(ThemeData theme) {
    final sizeIndex = _currentSizeIndex;
    final canShrink = sizeIndex > 0;
    final canGrow = sizeIndex < noteFontSizeLevels.length - 1;
    final isBold = _isInlineActive(Attribute.bold);
    final isItalic = _isInlineActive(Attribute.italic);
    final isBullet = _isListActive('bullet');
    final isOrdered = _isListActive('ordered');
    final isChecklist =
        _isListActive('checked') || _isListActive('unchecked');

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.55),
        border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.15))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            _toolbarIconButton(
              theme: theme,
              icon: Icons.format_bold,
              tooltip: 'Tebal',
              active: isBold,
              onPressed: () => _toggleAttribute(Attribute.bold, isBold),
            ),
            _toolbarIconButton(
              theme: theme,
              icon: Icons.format_italic,
              tooltip: 'Miring',
              active: isItalic,
              onPressed: () => _toggleAttribute(Attribute.italic, isItalic),
            ),
            _toolbarTextButton(
              theme: theme,
              label: 'A-',
              tooltip: 'Perkecil teks',
              onPressed: canShrink ? () => _stepFontSize(-1) : null,
            ),
            _toolbarTextButton(
              theme: theme,
              label: 'A+',
              tooltip: 'Perbesar teks',
              onPressed: canGrow ? () => _stepFontSize(1) : null,
            ),
            _toolbarIconButton(
              theme: theme,
              icon: Icons.format_list_bulleted,
              tooltip: 'Daftar poin',
              active: isBullet,
              onPressed: () => _toggleList(Attribute.ul, 'bullet'),
            ),
            _toolbarIconButton(
              theme: theme,
              icon: Icons.format_list_numbered,
              tooltip: 'Daftar angka',
              active: isOrdered,
              onPressed: () => _toggleList(Attribute.ol, 'ordered'),
            ),
            _toolbarIconButton(
              theme: theme,
              icon: Icons.checklist,
              tooltip: 'Checklist',
              active: isChecklist,
              onPressed: () => _toggleAttribute(Attribute.unchecked, isChecklist),
            ),
            const SizedBox(width: 4),
            _toolbarIconButton(
              theme: theme,
              icon: Icons.undo,
              tooltip: 'Undo',
              active: false,
              onPressed: _quillController.hasUndo ? _quillController.undo : null,
            ),
            _toolbarIconButton(
              theme: theme,
              icon: Icons.redo,
              tooltip: 'Redo',
              active: false,
              onPressed: _quillController.hasRedo ? _quillController.redo : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolbarIconButton({
    required ThemeData theme,
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      isSelected: active,
      color: active ? theme.colorScheme.primary : null,
      onPressed: onPressed,
    );
  }

  Widget _toolbarTextButton({
    required ThemeData theme,
    required String label,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(38, 36),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final keyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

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
            // Area Judul & Tags
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      hintText: 'Judul Catatan...',
                      border: InputBorder.none,
                    ),
                    maxLines: null,
                  ),
                  const SizedBox(height: 4),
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
                  const Divider(height: 16),
                ],
              ),
            ),

            // Area Isi Catatan (Rich Text Quill)
            Expanded(
              child: QuillEditor(
                controller: _quillController,
                focusNode: _editorFocusNode,
                scrollController: _editorScrollController,
                config: QuillEditorConfig(
                  placeholder: 'Mulai mengetik catatan atau ketuk ikon AI di bawah untuk bantuan...',
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  expands: true,
                  autoFocus: false,
                ),
              ),
            ),

            // Toolbar ringkas di atas keyboard
            _buildFormatToolbar(theme),

            // Bottom Bar AI Assistant (disembunyikan saat keyboard muncul agar toolbar tepat di atas keyboard)
            if (!keyboardVisible)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.4),
                  border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.1))),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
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
                          Text(
                            '${_currentPlainContent.length} karakter',
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.disabledColor),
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
