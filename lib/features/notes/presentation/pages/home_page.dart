import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_constants.dart';
import '../../data/models/note_model.dart';
import '../bloc/note_bloc.dart';
import '../bloc/note_event.dart';
import '../bloc/note_state.dart';
import '../widgets/note_card.dart';
import 'note_editor_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _searchController = TextEditingController();

  /// Data import yang sudah pernah ditangani, untuk mencegah navigasi ganda
  /// saat state lain (misal snackbar) ikut berubah.
  Map<String, String>? _handledImportedData;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _navigateToEditor([NoteModel? note, Map<String, String>? importedData]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteEditorPage(
          note: note,
          importedData: importedData,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'AI Notepad',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.key_outlined),
            tooltip: 'API Key Gemini',
            onPressed: _showApiKeyDialog,
          ),
          // Tombol Import File (TXT / PDF)
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Import File (TXT/PDF)',
            onPressed: () {
              context.read<NoteBloc>().add(ImportFileEvent());
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: BlocConsumer<NoteBloc, NoteState>(
        listener: (context, state) {
          var handled = false;

          // Tangani Pesan Sukses atau Error
          if (state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: theme.colorScheme.error,
              ),
            );
            handled = true;
          } else if (state.successMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.successMessage!),
                backgroundColor: theme.colorScheme.primary,
              ),
            );
            handled = true;
          }

          // Tangani navigasi otomatis setelah sukses Import File
          final importedData = state.importedData;
          if (importedData != null &&
              !identical(importedData, _handledImportedData)) {
            _handledImportedData = importedData;
            _navigateToEditor(null, importedData);
            handled = true;
          }

          // Bersihkan pesan & data import sekali pakai agar tidak
          // memicu snackbar/navigasi berulang pada perubahan state berikutnya.
          if (handled) {
            context.read<NoteBloc>().add(ClearTransientStateEvent());
          }
        },
        builder: (context, state) {
          if (state.status == NoteStatus.loading && state.notes.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari judul, isi, atau tag...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              context.read<NoteBloc>().add(const SearchNotesEvent(''));
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: theme.colorScheme.surfaceVariant.withOpacity(0.4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                  onChanged: (query) {
                    context.read<NoteBloc>().add(SearchNotesEvent(query));
                    setState(() {});
                  },
                ),
              ),

              // Daftar Catatan
              Expanded(
                child: state.filteredNotes.isEmpty
                    ? _buildEmptyState(theme, _searchController.text.isNotEmpty)
                    : ListView.builder(
                        itemCount: state.filteredNotes.length,
                        padding: const EdgeInsets.only(bottom: 80),
                        itemBuilder: (context, index) {
                          final note = state.filteredNotes[index];
                          return NoteCard(
                            note: note,
                            onTap: () => _navigateToEditor(note),
                            onPinToggle: () {
                              context.read<NoteBloc>().add(TogglePinNoteEvent(note));
                            },
                            onDelete: () {
                              _showDeleteConfirmDialog(context, note);
                            },
                            onShare: () {
                              _showShareBottomSheet(context, note);
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _navigateToEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Catatan Baru'),
      ),
    );
  }

  Future<void> _showApiKeyDialog() async {
    var input = AppConstants.geminiApiKey;
    final key = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('API Key Gemini'),
        content: TextFormField(
          initialValue: input,
          obscureText: true,
          onChanged: (value) => input = value,
          decoration: const InputDecoration(
            hintText: 'Tempel key dari Google AI Studio',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, input),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (key != null) await AppConstants.saveGeminiApiKey(key);
  }

  Widget _buildEmptyState(ThemeData theme, bool isSearching) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSearching ? Icons.search_off : Icons.note_alt_outlined,
              size: 72,
              color: theme.disabledColor.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              isSearching
                  ? 'Catatan tidak ditemukan'
                  : 'Belum ada catatan yang disimpan',
              style: theme.textTheme.titleMedium?.copyWith(color: theme.disabledColor),
            ),
            const SizedBox(height: 8),
            Text(
              isSearching
                  ? 'Coba gunakan kata kunci pencarian yang lain.'
                  : 'Tekan tombol "Catatan Baru" atau Import file dari pojok kanan atas.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.disabledColor),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmDialog(BuildContext context, NoteModel note) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Catatan?'),
        content: Text('Apakah kamu yakin ingin menghapus "${note.title.isEmpty ? "Tanpa Judul" : note.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () {
              Navigator.pop(ctx);
              context.read<NoteBloc>().add(DeleteNoteEvent(note.id));
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _showShareBottomSheet(BuildContext context, NoteModel note) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.text_snippet_outlined),
              title: const Text('Bagikan sebagai Teks'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<NoteBloc>().add(ShareNoteEvent(note, asFile: false));
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Bagikan sebagai File PDF'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<NoteBloc>().add(ShareNoteEvent(note, asFile: true, isPdf: true));
              },
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Bagikan sebagai File TXT'),
              onTap: () {
                Navigator.pop(ctx);
                context.read<NoteBloc>().add(ShareNoteEvent(note, asFile: true, isPdf: false));
              },
            ),
          ],
        ),
      ),
    );
  }
}