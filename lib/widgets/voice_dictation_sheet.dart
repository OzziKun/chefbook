import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/recipe.dart';
import '../providers/app_provider.dart';
import '../screens/recipe_detail_screen.dart';
import '../screens/recipe_editor_screen.dart';
import '../screens/settings_screen.dart';
import '../services/voice_platform_adapter.dart';
import '../services/voice_recognition_service.dart';
import '../theme/chef_theme.dart';
import 'ai_credits_badge.dart';

/// Двухрежимный лист голосовой диктовки (Free нативное STT + AI Pro аудио)
class VoiceDictationSheet extends StatefulWidget {
  final bool isRecipeMode;
  final String? customTitle;

  const VoiceDictationSheet._({
    required this.isRecipeMode,
    this.customTitle,
  });

  static Future<Recipe?> showForRecipe(BuildContext context) {
    return showModalBottomSheet<Recipe?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const VoiceDictationSheet._(isRecipeMode: true),
    );
  }

  static Future<String?> showForText(
    BuildContext context, {
    String? title,
  }) {
    return showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => VoiceDictationSheet._(
        isRecipeMode: false,
        customTitle: title,
      ),
    );
  }

  @override
  State<VoiceDictationSheet> createState() => _VoiceDictationSheetState();
}

class _VoiceDictationSheetState extends State<VoiceDictationSheet> {
  late final VoiceRecognitionService _voiceService;
  late final TextEditingController _transcriptCtrl;
  late VoiceRecognitionMode _mode;

  bool _isActive = false;
  bool _recordingAudioMode = false;
  bool _isProcessing = false;
  String _baseTextBeforeSpeech = '';
  Duration _elapsed = Duration.zero;
  Timer? _elapsedTimer;

  VoiceParseResult? _parseResult;
  String? _errorText;
  bool _permissionDenied = false;

  StreamSubscription<VoiceTranscriptEvent>? _transcriptSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<bool>? _listeningSub;

  @override
  void initState() {
    super.initState();
    final provider = context.read<AppProvider>();
    _voiceService = provider.voiceService;
    _mode = provider.settings.voiceRecognitionMode;
    _transcriptCtrl = TextEditingController();

    _transcriptSub = _voiceService.transcriptStream.listen(_onTranscriptEvent);
    _errorSub = _voiceService.errorStream.listen(_onVoiceError);
    _listeningSub = _voiceService.listeningStateStream.listen(_onListeningState);
  }

  void _onTranscriptEvent(VoiceTranscriptEvent event) {
    if (!mounted) return;
    final piece = event.text.trim();
    if (piece.isEmpty) return;

    final combined = _baseTextBeforeSpeech.isEmpty
        ? piece
        : '$_baseTextBeforeSpeech $piece';
    setState(() {
      _transcriptCtrl.text = combined;
      _transcriptCtrl.selection = TextSelection.collapsed(
        offset: combined.length,
      );
      _errorText = null;
    });
  }

  void _onVoiceError(String message) {
    if (!mounted) return;
    _elapsedTimer?.cancel();
    setState(() {
      _isActive = false;
      _recordingAudioMode = false;
      _errorText = message;
    });
  }

  void _onListeningState(bool listening) {
    if (!mounted) return;
    if (!listening && _isActive && !_recordingAudioMode) {
      _elapsedTimer?.cancel();
      setState(() => _isActive = false);
      if (widget.isRecipeMode &&
          _transcriptCtrl.text.trim().isNotEmpty &&
          !_isProcessing &&
          _parseResult?.rawTranscript != _transcriptCtrl.text.trim()) {
        unawaited(_parseCurrentTranscript());
      }
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _transcriptSub?.cancel();
    _errorSub?.cancel();
    _listeningSub?.cancel();
    if (_isActive) {
      if (_recordingAudioMode) {
        unawaited(_voiceService.cancelAudioRecording());
      } else {
        unawaited(_voiceService.cancelSpeech());
      }
    }
    _transcriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_isProcessing) return;
    if (_isActive) {
      await _stopCapture();
      return;
    }

    final provider = context.read<AppProvider>();
    final settings = provider.settings;
    final s = AppStrings.forCode(settings.localeCode);

    setState(() {
      _errorText = null;
      _permissionDenied = false;
    });

    final caps = await _voiceService.getCapabilities();
    if (!mounted) return;

    final granted = await _voiceService.requestPermission();
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _permissionDenied = true;
        _errorText = s.voicePermissionDeniedMsg;
      });
      return;
    }

    final useAiAudio = _mode.isAiPro &&
        settings.hasEffectiveAiAccess &&
        caps.audioRecordingAvailable;
    final canSpeech = caps.speechAvailable;

    if (!useAiAudio && !canSpeech) {
      setState(() => _errorText = s.voiceUnavailableHint);
      return;
    }

    _elapsedTimer?.cancel();
    _elapsed = Duration.zero;
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed += const Duration(seconds: 1));
    });

    if (useAiAudio) {
      setState(() {
        _isActive = true;
        _recordingAudioMode = true;
        _parseResult = null;
      });
      await _voiceService.startAudioRecording();
    } else {
      _baseTextBeforeSpeech = _transcriptCtrl.text.trim();
      setState(() {
        _isActive = true;
        _recordingAudioMode = false;
        _parseResult = null;
      });
      await _voiceService.startSpeech(
        localeId: settings.isEnglish ? 'en-US' : 'ru-RU',
      );
    }
  }

  Future<void> _stopCapture() async {
    _elapsedTimer?.cancel();
    final wasAudio = _recordingAudioMode;
    setState(() {
      _isActive = false;
      _recordingAudioMode = false;
      _isProcessing = true;
    });

    final provider = context.read<AppProvider>();
    final effectiveSettings = provider.settings.copyWith(
      voiceRecognitionMode: _mode,
    );

    if (wasAudio) {
      final audio = await _voiceService.stopAudioRecording();
      if (!mounted) return;
      if (audio == null) {
        final s = AppStrings.forCode(effectiveSettings.localeCode);
        setState(() {
          _isProcessing = false;
          _errorText = s.localeCode == 'en'
              ? 'Recording was too short or empty.'
              : 'Запись получилась слишком короткой или пустой.';
        });
        return;
      }

      if (widget.isRecipeMode) {
        final parsed = await _voiceService.processRecordedAudio(
          audio: audio,
          settings: effectiveSettings,
        );
        if (!mounted) return;
        if (parsed.effectiveMode == VoiceRecognitionMode.aiPro &&
            parsed.recipe != null) {
          await provider.consumeFreeAiCreditIfNeeded();
          if (!mounted) return;
        }
        setState(() {
          _isProcessing = false;
          if (parsed.rawTranscript.isNotEmpty) {
            _transcriptCtrl.text = parsed.rawTranscript;
          }
          _parseResult = parsed;
          _errorText = parsed.error;
        });
      } else {
        final res = await _voiceService.transcribeAudioForText(
          audio: audio,
          settings: effectiveSettings,
        );
        if (!mounted) return;
        final existing = _transcriptCtrl.text.trim();
        final nextPiece = (res.text ?? '').trim();
        if (nextPiece.isNotEmpty) {
          await provider.consumeFreeAiCreditIfNeeded();
          if (!mounted) return;
        }
        setState(() {
          _isProcessing = false;
          if (nextPiece.isNotEmpty) {
            _transcriptCtrl.text =
                existing.isEmpty ? nextPiece : '$existing $nextPiece';
          }
          _errorText = res.error;
        });
      }
      return;
    }

    await _voiceService.stopSpeech();
    if (!mounted) return;
    if (widget.isRecipeMode && _transcriptCtrl.text.trim().isNotEmpty) {
      await _parseCurrentTranscript();
    } else {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _parseCurrentTranscript() async {
    final provider = context.read<AppProvider>();
    final effectiveSettings = provider.settings.copyWith(
      voiceRecognitionMode: _mode,
    );
    setState(() {
      _isProcessing = true;
      _errorText = null;
    });

    final parsed = await _voiceService.parseDictatedTranscript(
      transcript: _transcriptCtrl.text,
      settings: effectiveSettings,
      modeOverride: _mode,
    );
    if (!mounted) return;
    if (parsed.effectiveMode == VoiceRecognitionMode.aiPro &&
        parsed.recipe != null) {
      await provider.consumeFreeAiCreditIfNeeded();
      if (!mounted) return;
    }
    setState(() {
      _isProcessing = false;
      _parseResult = parsed;
      _errorText = parsed.error;
    });
  }

  Future<void> _saveParsedRecipe(Recipe recipe, AppStrings s) async {
    final provider = context.read<AppProvider>();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);

    await provider.saveRecipe(recipe);
    if (!mounted) return;
    nav.pop(recipe);

    messenger?.clearSnackBars();
    messenger?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Text(s.importedSnack(recipe.title)),
        action: SnackBarAction(
          label: s.open,
          onPressed: () {
            nav.push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeDetailScreen(recipeId: recipe.id),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openInEditor(Recipe recipe) {
    final nav = Navigator.of(context);
    nav.pop(null);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeEditorScreen(initialRecipe: recipe),
      ),
    );
  }

  String _formatElapsed(Duration d) {
    final mins = d.inMinutes.toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final settings = provider.settings;
    final s = AppStrings.forCode(settings.localeCode);
    final cs = Theme.of(context).colorScheme;
    final parsedRecipe = _parseResult?.recipe;

    final statusLabel = _isProcessing
        ? s.voiceProcessing
        : _isActive
            ? (_recordingAudioMode ? s.voiceRecordingAi : s.voiceListening)
            : s.voiceTapToSpeak;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.customTitle ??
                          (widget.isRecipeMode
                              ? s.voiceSheetTitleRecipe
                              : s.voiceSheetTitleText),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: s.voiceOpenSettingsBtn,
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedButton<VoiceRecognitionMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: VoiceRecognitionMode.deviceFree,
                    icon: const Icon(Icons.mic_none_rounded, size: 17),
                    label: Text(s.voiceModeFreeLabel),
                  ),
                  ButtonSegment(
                    value: VoiceRecognitionMode.aiPro,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                    label: Text(s.voiceModeAiProLabel),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: _isActive || _isProcessing
                    ? null
                    : (next) {
                        setState(() {
                          _mode = next.first;
                          _parseResult = null;
                          _errorText = null;
                        });
                      },
              ),
              if (_mode.isAiPro && settings.isUsingTrialAiCredits) ...[
                const SizedBox(height: 10),
                AiCreditsBadge(
                  settings: settings,
                  compact: true,
                  onOpenSettings: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
              if (_mode.isAiPro && !settings.hasEffectiveAiAccess) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: cs.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.voiceNoKeyFallbackBanner,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: cs.onSecondaryContainer),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                        child: Text(s.voiceOpenSettingsBtn),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _toggleMic,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isActive
                              ? cs.errorContainer
                              : (_mode.isAiPro
                                  ? cs.tertiaryContainer
                                  : cs.primaryContainer),
                          border: Border.all(
                            color: _isActive
                                ? cs.error
                                : (_mode.isAiPro ? cs.tertiary : cs.primary),
                            width: _isActive ? 3 : 1.5,
                          ),
                          boxShadow: _isActive
                              ? [
                                  BoxShadow(
                                    color: cs.error.withValues(alpha: 0.28),
                                    blurRadius: 16,
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        child: _isProcessing
                            ? const Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(strokeWidth: 3),
                              )
                            : Icon(
                                _isActive
                                    ? Icons.stop_rounded
                                    : Icons.mic_rounded,
                                size: 36,
                                color: _isActive
                                    ? cs.onErrorContainer
                                    : (_mode.isAiPro
                                        ? cs.onTertiaryContainer
                                        : cs.onPrimaryContainer),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _isActive
                          ? '$statusLabel (${_formatElapsed(_elapsed)})'
                          : statusLabel,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: _isActive ? FontWeight.w600 : null,
                            color: _isActive ? cs.error : cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _permissionDenied
                        ? cs.errorContainer
                        : cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                  child: Text(
                    _errorText!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _permissionDenied
                              ? cs.onErrorContainer
                              : cs.onSurface,
                        ),
                  ),
                ),
              ],
              if (_parseResult?.warning != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
                  ),
                  child: Text(
                    _parseResult!.warning!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _transcriptCtrl,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: s.voiceTranscriptLabel,
                  hintText: s.voiceTranscriptHint,
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              if (widget.isRecipeMode)
                FilledButton.tonalIcon(
                  onPressed: _isProcessing || _isActive
                      ? null
                      : _parseCurrentTranscript,
                  icon: const Icon(Icons.auto_fix_high_rounded),
                  label: Text(s.voiceParseRecipeBtn),
                )
              else
                FilledButton.icon(
                  onPressed: _isProcessing || _isActive
                      ? null
                      : () => Navigator.pop(context, _transcriptCtrl.text.trim()),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(s.voiceInsertTextBtn),
                ),
              if (widget.isRecipeMode && parsedRecipe != null) ...[
                const SizedBox(height: 14),
                _ParsedRecipePreviewCard(
                  recipe: parsedRecipe,
                  effectiveMode: _parseResult!.effectiveMode,
                  s: s,
                  onEdit: () => _openInEditor(parsedRecipe),
                  onSave: () => _saveParsedRecipe(parsedRecipe, s),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ParsedRecipePreviewCard extends StatelessWidget {
  final Recipe recipe;
  final VoiceRecognitionMode effectiveMode;
  final AppStrings s;
  final VoidCallback onEdit;
  final VoidCallback onSave;

  const _ParsedRecipePreviewCard({
    required this.recipe,
    required this.effectiveMode,
    required this.s,
    required this.onEdit,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sections = <String>{
      for (final ing in recipe.ingredients)
        if (ing.hasSection) ing.section!.trim(),
      for (final step in recipe.steps)
        if (step.hasSection) step.section!.trim(),
    }.toList();

    return Card(
      color: cs.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    recipe.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: effectiveMode.isAiPro
                        ? cs.tertiaryContainer
                        : cs.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    effectiveMode.isAiPro
                        ? s.voiceModeBadgePro
                        : s.voiceModeBadgeFree,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: effectiveMode.isAiPro
                              ? cs.onTertiaryContainer
                              : cs.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${recipe.ingredients.length} ${s.t('ингр.', 'ing.')} · ${recipe.steps.length} ${s.t('шаг.', 'step(s)')}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
            if (sections.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final sec in sections)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(sec),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: Text(s.voiceEditRecipeBtn),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onSave,
                    icon: const Icon(Icons.save_rounded, size: 18),
                    label: Text(s.voiceSaveRecipeBtn),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
