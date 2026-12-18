import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/chef_note.dart';
import '../providers/app_provider.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/voice_dictation_sheet.dart';

/// Блокнот заметок шефа (пропорции, температуры, поставщики, идеи меню)
class NotesScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const NotesScreen({super.key, this.onOpenDrawer});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  static const _uuid = Uuid();
  static const List<String> _noteTags = [
    'Все',
    'Пропорции',
    'Температуры',
    'Поставщики',
    'Идеи меню',
    'Проработки',
  ];

  String _selectedTag = 'Все';
  String _search = '';
  bool _showSearch = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;

    final filtered = provider.notes.where((n) {
      if (_selectedTag != 'Все' && n.tag != _selectedTag) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        return n.title.toLowerCase().contains(q) ||
            n.content.toLowerCase().contains(q);
      }
      return true;
    }).toList()
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
        return b.updatedAt.compareTo(a.updatedAt);
      });

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                tooltip: s.menuTooltip,
                icon: const Icon(Icons.menu_rounded),
                onPressed: widget.onOpenDrawer,
              )
            : null,
        title: _showSearch
            ? TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: s.searchNotesHint,
                  border: InputBorder.none,
                  filled: false,
                ),
                onChanged: (v) => setState(() => _search = v),
              )
            : Text(s.chefNotesTitle),
        actions: [
          IconButton(
            tooltip: _showSearch ? s.closeSearch : s.search,
            icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) _search = '';
              });
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'notes_fab',
        onPressed: () => _openNoteEditor(context, provider, s),
        icon: const Icon(Icons.edit_note_rounded),
        label: Text(s.noteFab),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final tag in _noteTags)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(s.noteTagLabel(tag)),
                          selected: _selectedTag == tag,
                          onSelected: (_) => setState(() => _selectedTag = tag),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.sticky_note_2_outlined,
                                size: 56,
                                color: cs.outline,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.noNotesYet,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.noNotesSubtitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = constraints.maxWidth >= 760 ? 3 : 2;
                          return GridView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.92,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, idx) {
                              final note = filtered[idx];
                              final accent = ChefPalette.noteAccentColors[
                                  note.colorIndex.abs() %
                                      ChefPalette.noteAccentColors.length];
                              return Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => _openNoteEditor(
                                    context,
                                    provider,
                                    s,
                                    existing: note,
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(height: 4, color: accent),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  if (note.isPinned)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                              right: 4),
                                                      child: Icon(
                                                        Icons.push_pin_rounded,
                                                        size: 14,
                                                        color: accent,
                                                      ),
                                                    ),
                                                  Expanded(
                                                    child: Text(
                                                      note.title.isEmpty
                                                          ? s.untitled
                                                          : note.title,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleSmall,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Expanded(
                                                child: Text(
                                                  note.content,
                                                  maxLines: 6,
                                                  overflow: TextOverflow.fade,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: cs.onSurface
                                                            .withValues(
                                                                alpha: 0.85),
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      '${ChefFormatters.formatShortDate(note.updatedAt, localeCode: s.localeCode)} · #${s.noteTagLabel(note.tag)}',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelSmall,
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
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openNoteEditor(
    BuildContext context,
    AppProvider provider,
    AppStrings s, {
    ChefNote? existing,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    var tag = existing?.tag ?? 'Проработки';
    var isPinned = existing?.isPinned ?? false;
    var colorIdx = existing?.colorIndex ?? 0;

    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          existing == null ? s.newNote : s.editNote,
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: s.dictateNoteTooltip,
                        icon: const Icon(Icons.mic_rounded),
                        onPressed: () async {
                          final dictated = await VoiceDictationSheet.showForText(
                            ctx,
                            title: s.dictateNoteTooltip,
                          );
                          if (!ctx.mounted ||
                              dictated == null ||
                              dictated.trim().isEmpty) {
                            return;
                          }
                          final existingText = contentCtrl.text.trim();
                          contentCtrl.text = existingText.isEmpty
                              ? dictated.trim()
                              : '$existingText\n${dictated.trim()}';
                        },
                      ),
                      IconButton(
                        tooltip: isPinned ? s.unpin : s.pin,
                        icon: Icon(
                          isPinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          color: isPinned
                              ? Theme.of(ctx).colorScheme.primary
                              : null,
                        ),
                        onPressed: () =>
                            setSheetState(() => isPinned = !isPinned),
                      ),
                      if (existing != null)
                        IconButton(
                          tooltip: s.delete,
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: Theme.of(ctx).colorScheme.error,
                          ),
                          onPressed: () => Navigator.pop(ctx, 'delete'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: s.titleLabel,
                      hintText: s.noteTitleHint,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: contentCtrl,
                    minLines: 4,
                    maxLines: 10,
                    decoration: InputDecoration(
                      labelText: s.noteBodyLabel,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in _noteTags.where((e) => e != 'Все'))
                        ChoiceChip(
                          label: Text(s.noteTagLabel(t)),
                          selected: tag == t,
                          onSelected: (_) => setSheetState(() => tag = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(s.colorLabel,
                          style: Theme.of(ctx).textTheme.bodySmall),
                      const SizedBox(width: 10),
                      for (var i = 0;
                          i < ChefPalette.noteAccentColors.length;
                          i++)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setSheetState(() => colorIdx = i),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: ChefPalette.noteAccentColors[i],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colorIdx == i
                                      ? Theme.of(ctx).colorScheme.onSurface
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(ctx, 'save'),
                      child: Text(s.saveNote),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (action == 'delete' && existing != null) {
      await provider.deleteNote(existing.id);
    } else if (action == 'save') {
      final now = DateTime.now().toUtc();
      await provider.saveNote(
        ChefNote(
          id: existing?.id ?? _uuid.v4(),
          title: titleCtrl.text.trim(),
          content: contentCtrl.text.trim(),
          tag: tag,
          isPinned: isPinned,
          colorIndex: colorIdx,
          createdAt: existing?.createdAt ?? now,
          updatedAt: now,
        ),
      );
    }
    titleCtrl.dispose();
    contentCtrl.dispose();
  }
}
