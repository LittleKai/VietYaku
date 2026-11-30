import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform_features.dart';
import '../../../shared/widgets/entry_edit_dialog.dart';
import '../../../shared/widgets/markdown_body_view.dart';
import '../../../shared/widgets/tts_button.dart';
import '../../ai_translation/application/ai_settings_controller.dart';
import '../../ai_translation/domain/ai_lookup_result.dart';
import '../../ai_translation/presentation/ai_lookup_dialog.dart';
import '../../dictionary/application/dictionaries_provider.dart';
import '../../dictionary_sync/application/dictionary_sync_controller.dart';
import '../../dictionary_sync/domain/shared_dictionary_entry.dart';
import '../../glossary/application/glossary_service_provider.dart';
import '../../glossary/domain/glossary_term.dart';
import '../../glossary/presentation/glossary_update_dialog.dart';
import '../../settings/settings_provider.dart';
import '../application/lookup_controller.dart';
import '../application/online_lookup_controller.dart';
import '../application/token_selection.dart';
import '../application/translation_controller.dart';
import '../domain/lookup_dictionary_type.dart';
import '../domain/meaning_panel_layout.dart';
import '../domain/translation_engine.dart';
import 'online_lookup_dialog.dart';

/// Panel "Nghĩa": header (từ + reading + 🔊 + ✏️) + nội dung tra từ điển.
class LacVietPanel extends ConsumerWidget {
  const LacVietPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(lookupControllerProvider);
    final mode = ref.watch(translationControllerProvider.select((s) => s.mode));
    final isAdmin = ref.watch(
      dictionarySyncProvider.select((state) => state.isAdmin),
    );
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selection = ref.watch(tokenSelectionProvider);
    final popupTypes = ref.watch(
      settingsProvider.select((s) => s.popupDictionaryTypesFor(mode)),
    );
    final isWide = MediaQuery.sizeOf(context).width >= compactWidthBreakpoint;
    final hiddenTypes =
        isWide && selection?.origin == TokenSelectionOrigin.source
        ? popupTypes
        : const <LookupDictionaryType>[];
    final layout = ref.watch(
      settingsProvider.select((s) => s.meaningPanelLayoutFor(mode)),
    );
    final visibleSections = orderMeaningSections(
      result?.sections ?? const [],
      layout,
      hiddenTypes,
    );
    final glossaryStatus = result == null
        ? null
        : ref
            .watch(glossaryEntryStatusProvider((mode: mode, word: result.word)))
            .valueOrNull;
    final hasGlossary =
        glossaryStatus != null &&
        (glossaryStatus.global != null || glossaryStatus.user != null);
    final dicts = ref.watch(dictionariesProvider).valueOrNull;
    final existsInVp = dicts != null &&
        result != null &&
        (dicts.vietPhrase.entries[result.word]?.trim().isNotEmpty == true);
    final existsInUser = dicts != null &&
        result != null &&
        (dicts.userDict.entries[result.word]?.trim().isNotEmpty == true);
    final existsInTarget = isAdmin ? existsInVp : existsInUser;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result == null)
          const Expanded(
            child: Center(
              child: Text(
                'Nháy chuột vào chữ trong ô Nguồn\nhoặc kết quả dịch',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  // Tô đen + copy được cả cụm từ · phát âm · Hán Việt trong
                  // một lượt kéo chuột (Ctrl+C hoặc menu chuột phải).
                  child: SelectionArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Text(
                              result.matchedKey ?? result.word,
                              style: theme.textTheme.titleLarge,
                            ),
                            if (hasGlossary)
                              SelectionContainer.disabled(
                                child: _GlossaryIndicatorBadge(
                                  mode: mode,
                                  globalTerm: glossaryStatus.global,
                                  userTerm: glossaryStatus.user,
                                ),
                              ),
                          ],
                        ),
                        if (result.reading != null || result.hanViet != null)
                          Text.rich(
                            TextSpan(
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              children: [
                                if (result.reading != null)
                                  TextSpan(text: result.reading!),
                                if (result.reading != null &&
                                    result.hanViet != null)
                                  const TextSpan(text: ' · '),
                                if (result.hanViet != null) ...[
                                  const TextSpan(text: '('),
                                  const TextSpan(
                                    text: 'Hán Việt',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  TextSpan(text: ': ${result.hanViet})'),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                _OnlineLookupButton(
                  color: isDark
                      ? const Color(0xFF4FC3F7)
                      : const Color(0xFF0288D1),
                ),
                _AiLookupButton(
                  color: isDark
                      ? const Color(0xFFCE93D8)
                      : const Color(0xFF8E24AA),
                ),
                TtsButton(
                  textProvider: () => result.matchedKey ?? result.word,
                  mode: mode,
                  tooltip: 'Đọc từ',
                  color: isDark
                      ? const Color(0xFFCE93D8)
                      : const Color(0xFF7B1FA2),
                ),
                IconButton(
                  icon: Icon(
                    existsInTarget
                        ? Icons.edit_note_rounded
                        : Icons.post_add_rounded,
                    color: isDark
                        ? const Color(0xFFFFB74D)
                        : const Color(0xFFE65100),
                  ),
                  tooltip: isAdmin
                      ? (existsInVp
                          ? 'Sửa vào VietPhrase'
                          : 'Thêm vào VietPhrase')
                      : (existsInUser
                          ? 'Sửa vào UserDict'
                          : 'Thêm vào UserDict'),
                  onPressed: () => isAdmin
                      ? showSharedEntryEditDialog(
                          context,
                          ref,
                          word: result.word,
                          kind: SharedDictionaryKind.vietPhrase,
                          title: existsInVp
                              ? 'Sửa vào VietPhrase'
                              : 'Thêm vào VietPhrase',
                        )
                      : showEntryEditDialog(
                          context,
                          ref,
                          word: result.word,
                          toNames: false,
                          title: existsInUser
                              ? 'Sửa vào UserDict'
                              : 'Thêm vào UserDict',
                        ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: visibleSections.isEmpty
                  ? SelectableText(
                      'Không tìm thấy trong từ điển.',
                      style: ref.watch(
                        settingsProvider.select(
                          (s) => s.paneTextStyleFor(PaneId.meaning),
                        ),
                      ),
                    )
                  : _MeaningSections(sections: visibleSections),
            ),
          ),
        ],
      ],
    );
  }
}

/// Màu nhãn `<<Từ điển>>` theo loại từ điển trong ô Nghĩa.
Color meaningLabelColor(String label, ColorScheme scheme) {
  switch (label) {
    case 'UserDict':
      return scheme.tertiary;
    case 'Names':
      return const Color(0xFF00897B); // teal
    case 'VietPhrase':
      return const Color(0xFF3949AB); // indigo
    case 'Lạc Việt':
      return const Color(0xFFD81B60); // pink
    case 'Nhật Việt':
      return const Color(0xFFE65100); // deep orange
    case 'Cedict':
    case 'Babylon':
      return const Color(0xFF6A1B9A); // purple
    case 'Thiều Chửu':
      return const Color(0xFF00838F); // cyan
    case 'Trung Việt':
      return const Color(0xFFC62828); // red
    case 'Mazii':
      return const Color(0xFF2E7D32); // green
    case 'Mazii Trung-Việt':
      return const Color(0xFFEF6C00); // orange
    case 'Mazii Online':
      return const Color(0xFF43A047); // light green
    case 'Google Dịch':
      return const Color(0xFF1565C0); // blue
    case 'Jisho':
      return const Color(0xFF00695C); // dark teal
    case 'Weblio 日中':
      return const Color(0xFFAD1457); // dark pink
    case 'Youdao 中英':
      return const Color(0xFF5E35B1); // deep purple
    case 'AI Dịch':
    case 'AI Tra Cứu':
    case 'AI Dịch (Cả câu)':
    case 'AI tách từ':
      return const Color(0xFF8E24AA); // purple
    default:
      return scheme.primary;
  }
}

/// Lọc + sắp xếp mục theo độ dài cụm từ (dài trước) rồi tới bố cục người dùng
/// đặt trong Cài đặt.
///
/// Các mục ngữ cảnh cả câu (`AI Dịch (Cả câu)`, `Phiên Âm English`) xếp sau các
/// mục từ điển của từ/cụm con. Mục có loại lạ (nhãn chưa map được) luôn hiện
/// và xếp cuối cùng — thà thừa còn hơn nuốt mất nghĩa.
///
/// Sắp xếp ỔN ĐỊNH theo vị trí của loại từ điển: nhiều mục cùng độ dài và cùng
/// loại (VD các nguồn online) giữ nguyên thứ tự `lookup()` sinh ra.
List<LookupSection> orderMeaningSections(
  List<LookupSection> sections,
  MeaningPanelLayout layout,
  List<LookupDictionaryType> hiddenByPopup,
) {
  final kept = <(int, int, int, int, LookupSection)>[];
  for (var i = 0; i < sections.length; i++) {
    final section = sections[i];
    final type = section.dictionaryType;
    if (type != null) {
      if (hiddenByPopup.contains(type)) continue;
      if (!layout.isVisible(type)) continue;
    }
    final tier = _sectionTier(section, type);
    final phraseLen = tier == 0 ? section.word.runes.length : 0;
    kept.add((tier, -phraseLen, layout.indexOf(type), i, section));
  }
  kept.sort((a, b) {
    final byTier = a.$1.compareTo(b.$1);
    if (byTier != 0) return byTier;
    final byLen = a.$2.compareTo(b.$2);
    if (byLen != 0) return byLen;
    final byType = a.$3.compareTo(b.$3);
    return byType != 0 ? byType : a.$4.compareTo(b.$4);
  });
  return [for (final row in kept) row.$5];
}

int _sectionTier(LookupSection section, LookupDictionaryType? type) {
  if (type == null) return 2;
  if (type == LookupDictionaryType.phonetic ||
      section.label == 'AI Dịch (Cả câu)') {
    return 1;
  }
  return 0;
}

/// Chỉ mục AI mới có thân Markdown/JSON; các từ điển offline là text thuần nên
/// giữ nguyên đường render cũ (nhanh hơn, không đụng bố cục đang dùng).
bool _isMarkdown(LookupSection section) =>
    LookupDictionaryType.ai.matchesLabel(section.label);

/// Danh sách mục tra từ điển, mỗi mục có nhãn `<<Từ điển>>` màu riêng.
class _MeaningSections extends ConsumerWidget {
  const _MeaningSections({required this.sections});

  final List<LookupSection> sections;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final style = ref.watch(
      settingsProvider.select((s) => s.paneTextStyleFor(PaneId.meaning)),
    );
    final hasAiKey = ref.watch(
      aiSettingsControllerProvider.select(
        (s) => s.valueOrNull?.hasConfiguredKey ?? false,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < sections.length; i++) ...[
          if (i > 0) Divider(color: scheme.outlineVariant, height: 16),
          if (_isMarkdown(sections[i])) ...[
            // Mục AI: thân là Markdown (mục cũ) hoặc JSON (mục mới) → render
            // thành bố cục thật thay vì hiện nguyên `**`, `###`.
            SelectableText.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(text: '${sections[i].word} '),
                  TextSpan(
                    text: '<<${sections[i].label}>>',
                    style: TextStyle(
                      color: meaningLabelColor(sections[i].label, scheme),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            MarkdownBodyView(
              data: aiBodyToMarkdown(sections[i].word, sections[i].body),
              style: style,
            ),
          ] else if (sections[i].label == 'Weblio 日中') ...[
            _WeblioSectionView(
              section: sections[i],
              style: style,
              hasAiKey: hasAiKey,
            ),
          ] else
            SelectableText.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(text: '${sections[i].word} '),
                  TextSpan(
                    text: '<<${sections[i].label}>>',
                    style: TextStyle(
                      color: meaningLabelColor(sections[i].label, scheme),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(
                    text: sections[i].body.contains('\n')
                        ? '\n${sections[i].body}'
                        : ' ${sections[i].body}',
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _WeblioSectionView extends ConsumerStatefulWidget {
  const _WeblioSectionView({
    required this.section,
    required this.style,
    required this.hasAiKey,
  });

  final LookupSection section;
  final TextStyle style;
  final bool hasAiKey;

  @override
  ConsumerState<_WeblioSectionView> createState() => _WeblioSectionViewState();
}

class _WeblioSectionViewState extends ConsumerState<_WeblioSectionView> {
  (String, String)? _lastAutoGoogle;

  @override
  void initState() {
    super.initState();
    _maybeAutoTranslateWithGoogle();
  }

  @override
  void didUpdateWidget(covariant _WeblioSectionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeAutoTranslateWithGoogle();
  }

  void _maybeAutoTranslateWithGoogle() {
    final section = widget.section;
    final key = (section.word, section.body);
    if (!isRawWeblioBody(section.body) || _lastAutoGoogle == key) return;
    _lastAutoGoogle = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        translateWeblioSectionWithGoogle(
          ref,
          word: section.word,
          body: section.body,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final section = widget.section;
    final style = widget.style;
    if (!widget.hasAiKey) {
      return SelectableText.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: '${section.word} '),
            TextSpan(
              text: '<<${section.label}>>',
              style: TextStyle(
                color: meaningLabelColor(section.label, scheme),
                fontWeight: FontWeight.bold,
              ),
            ),
            TextSpan(
              text: section.body.contains('\n')
                  ? '\n${section.body}'
                  : ' ${section.body}',
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            SelectableText.rich(
              TextSpan(
                style: style,
                children: [
                  TextSpan(text: '${section.word} '),
                  TextSpan(
                    text: '<<${section.label}>>',
                    style: TextStyle(
                      color: meaningLabelColor(section.label, scheme),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            _WeblioAiTranslateButton(section: section),
          ],
        ),
        SelectableText(section.body, style: style),
      ],
    );
  }
}

class _WeblioAiTranslateButton extends ConsumerStatefulWidget {
  const _WeblioAiTranslateButton({required this.section});

  final LookupSection section;

  @override
  ConsumerState<_WeblioAiTranslateButton> createState() =>
      _WeblioAiTranslateButtonState();
}

class _WeblioAiTranslateButtonState
    extends ConsumerState<_WeblioAiTranslateButton> {
  bool _loading = false;

  Future<void> _translate() async {
    if (_loading) return;
    setState(() => _loading = true);
    final error = await translateWeblioSectionWithAi(
      ref,
      word: widget.section.word,
      body: widget.section.body,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 26,
      child: TextButton.icon(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          visualDensity: VisualDensity.compact,
          textStyle: const TextStyle(fontSize: 12),
        ),
        icon: _loading
            ? const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.8),
              )
            : const Icon(Icons.auto_awesome, size: 14),
        label: Text(_loading ? 'Đang dịch…' : 'Dịch AI'),
        onPressed: _loading ? null : _translate,
      ),
    );
  }
}

/// Nút tra online: mở dialog tra song song Mazii + Google Dịch.
class _OnlineLookupButton extends ConsumerWidget {
  const _OnlineLookupButton({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final word = ref.watch(
      lookupControllerProvider.select((r) => r?.word ?? ''),
    );
    if (word.isEmpty) return const SizedBox.shrink();

    final dicts = ref.watch(dictionariesProvider).valueOrNull;
    final hasOnline =
        dicts != null && dicts.onlineDict.entries.containsKey(word);

    return IconButton(
      icon: Icon(
        hasOnline ? Icons.travel_explore_outlined : Icons.travel_explore,
        color: color,
      ),
      tooltip: hasOnline
          ? 'Tra lại online (theo nguồn đã bật trong Cài đặt)'
          : 'Tra online (theo nguồn đã bật trong Cài đặt)',
      onPressed: () => showOnlineLookupDialog(context, ref, word: word),
    );
  }
}

/// Nút tra AI: mở dialog gọi AI tra cứu và phân tích ngữ pháp.
class _AiLookupButton extends ConsumerWidget {
  const _AiLookupButton({this.color});

  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final word = ref.watch(
      lookupControllerProvider.select((r) => r?.word ?? ''),
    );
    if (word.isEmpty) return const SizedBox.shrink();

    final aiSettings = ref.watch(aiSettingsControllerProvider).valueOrNull;
    if (aiSettings == null || !aiSettings.hasConfiguredKey) {
      return const SizedBox.shrink();
    }

    final dicts = ref.watch(dictionariesProvider).valueOrNull;
    final hasAi = dicts != null && dicts.aiDict.entries.containsKey(word);

    return IconButton(
      icon: Icon(
        hasAi ? Icons.auto_awesome_outlined : Icons.auto_awesome,
        color: color,
      ),
      tooltip: hasAi
          ? 'Dịch lại bằng AI (${aiSettings.activeService.label})'
          : 'Tra cứu & Phân tích AI (${aiSettings.activeService.label})',
      onPressed: () => showAiLookupDialog(context, ref, word: word),
    );
  }
}

/// Huy hiệu nhỏ cạnh tiêu đề từ khi từ đã tồn tại trong User/Global Glossary.
class _GlossaryIndicatorBadge extends ConsumerWidget {
  const _GlossaryIndicatorBadge({
    required this.mode,
    required this.globalTerm,
    required this.userTerm,
  });

  final TranslationMode mode;
  final GlossaryTerm? globalTerm;
  final GlossaryTerm? userTerm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasUser = userTerm != null;
    final hasGlobal = globalTerm != null;
    final color = hasUser
        ? (isDark ? const Color(0xFF4DB6AC) : const Color(0xFF00897B))
        : (isDark ? const Color(0xFFCE93D8) : const Color(0xFF6A1B9A));

    final tooltipLines = <String>[
      if (hasUser) 'User Glossary: ${userTerm!.target}',
      if (hasGlobal) 'Global Glossary: ${globalTerm!.target}',
    ];
    final label = hasUser && !hasGlobal ? 'User Glossary' : 'Glossary';
    final editTarget = userTerm ?? globalTerm!;

    return Tooltip(
      message: tooltipLines.join('\n'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showGlossaryEditDialog(
            context,
            ref,
            term: editTarget,
            mode: mode,
            isUserGlossary: hasUser,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.45)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.menu_book_rounded, size: 13, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

