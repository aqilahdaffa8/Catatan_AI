import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../bloc/note_bloc.dart';
import '../bloc/note_event.dart';
import '../bloc/note_state.dart';

enum AiApplyMode { title, replace, append }

class AiAssistantModal extends StatefulWidget {
  final String currentContent;
  final void Function(String result, AiApplyMode mode) onApplyResult;

  const AiAssistantModal({
    super.key,
    required this.currentContent,
    required this.onApplyResult,
  });

  @override
  State<AiAssistantModal> createState() => _AiAssistantModalState();
}

class _AiAssistantModalState extends State<AiAssistantModal> {
  final TextEditingController _questionController = TextEditingController();
  AiApplyMode _mode = AiApplyMode.append;

  @override
  void dispose() {
    _questionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: BlocBuilder<NoteBloc, NoteState>(
        builder: (context, state) {
          final isLoading = state.aiStatus == AiStatus.loading;
          final hasResult = state.aiStatus == AiStatus.success && state.aiResult != null;
          final hasError = state.aiStatus == AiStatus.error && state.aiErrorMessage != null;

          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.disabledColor.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Judul Modal
                Row(
                  children: [
                    Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(
                      'Gemini AI Assistant',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Pilihan Tombol Aksi AI
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildAiButton(
                      context: context,
                      icon: Icons.title,
                      label: 'Auto-Title',
                      onPressed: isLoading ? null : () {
                        setState(() => _mode = AiApplyMode.title);
                        context.read<NoteBloc>().add(TriggerAiTitleEvent(widget.currentContent));
                      },
                    ),
                    _buildAiButton(
                      context: context,
                      icon: Icons.summarize_outlined,
                      label: 'Rangkum Catatan',
                      onPressed: isLoading ? null : () {
                        setState(() => _mode = AiApplyMode.append);
                        context.read<NoteBloc>().add(TriggerAiSummarizeEvent(widget.currentContent));
                      },
                    ),
                    _buildAiButton(
                      context: context,
                      icon: Icons.auto_fix_high_outlined,
                      label: 'Rapikan Teks',
                      onPressed: isLoading ? null : () {
                        setState(() => _mode = AiApplyMode.replace);
                        context.read<NoteBloc>().add(TriggerAiPolishEvent(widget.currentContent));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Input Ask AI (Tanya Jawab Konteks)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _questionController,
                        decoration: InputDecoration(
                          hintText: 'Tanya sesuatu tentang catatan ini...',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          isDense: true,
                        ),
                        enabled: !isLoading,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: isLoading ? null : () {
                        if (_questionController.text.trim().isNotEmpty) {
                          setState(() => _mode = AiApplyMode.append);
                          context.read<NoteBloc>().add(
                            TriggerAiAskEvent(widget.currentContent, _questionController.text),
                          );
                        }
                      },
                      icon: const Icon(Icons.send, size: 18),
                      tooltip: 'Kirim Pertanyaan',
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Area Loading
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Column(
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text('Gemini sedang berpikir...'),
                        ],
                      ),
                    ),
                  ),

                // Area Pesan Error AI (tampil langsung di dalam bottom sheet)
                if (hasError && !isLoading)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: theme.colorScheme.error.withOpacity(0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: theme.colorScheme.error,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SelectableText(
                            state.aiErrorMessage!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Area Hasil Output AI
                if (hasResult && !isLoading) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.colorScheme.primary.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hasil AI:',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        MarkdownBody(
                          data: state.aiResult!,
                          selectable: true,
                          styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                            p: theme.textTheme.bodyMedium,
                            listBullet: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Tombol Terapkan Hasil ke Editor
                  ElevatedButton.icon(
                    onPressed: () {
                      widget.onApplyResult(state.aiResult!, _mode);
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.check),
                    label: Text(switch (_mode) {
                      AiApplyMode.title => 'Gunakan sebagai Judul',
                      AiApplyMode.replace => 'Ganti Isi Catatan',
                      AiApplyMode.append => 'Sisipkan ke Catatan',
                    }),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAiButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      onPressed: onPressed,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}