// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/dictionary/application/dictionaries_provider.dart';
import '../../features/dictionary/data/dictionary_repository.dart';
import '../../features/dictionary/data/user_dict_service.dart';
import '../../features/dictionary/domain/entry_impact.dart';
import '../../features/dictionary_search/domain/dictionary_search.dart';
import '../../features/dictionary_sync/application/dictionary_sync_controller.dart';
import '../../features/dictionary_sync/data/shared_dictionary_service.dart';
import '../../features/dictionary_sync/domain/shared_dictionary_entry.dart';
import '../../features/glossary/application/glossary_service_provider.dart';
import '../../features/glossary/application/glossary_sync_controller.dart';
import '../../features/glossary/application/user_glossary_service_provider.dart';
import '../../features/glossary/data/glossary_service.dart';
import '../../features/glossary/data/user_glossary_service.dart';
import '../../features/glossary/domain/glossary_term.dart';
import '../../features/glossary/presentation/glossary_update_dialog.dart';
import '../../features/settings/settings_provider.dart';
import '../../features/translation/application/lookup_controller.dart';
import '../../features/translation/application/trad2simp_provider.dart';
import '../../features/translation/application/translation_controller.dart';
import '../../features/translation/domain/reading_extractor.dart';
import '../../features/translation/domain/translation_engine.dart';
import '../../features/translation/domain/vietphrase_value.dart';
import 'app_dialog.dart';
import 'feature_help_button.dart';

/// Dialog sửa nghĩa / thêm entry vào UserDict (hoặc UserNames overlay).
/// Lưu xong: reload từ điển + dịch lại văn bản hiện tại ngay.
Future<void> showEntryEditDialog(
  BuildContext context,
  WidgetRef ref, {
  required String word,
  required bool toNames,
  String? title,
  String? initialMeaning,
}) async {
  final dicts = ref.read(dictionariesProvider).valueOrNull;
  final mode = ref.read(currentModeProvider);
  final settings = ref.read(settingsProvider);
  String normKey(String key) => lookupKeyOf(ref, key);
  bool targetDictHasEntry(String key) {
    if (dicts == null) return false;
    final k = normKey(key);
    final val = toNames
        ? (dicts.names.entries[k] ?? dicts.names.entries[key])
        : (dicts.userDict.entries[k] ?? dicts.userDict.entries[key]);
    return val != null && val.trim().isNotEmpty;
  }

  String? targetDictMeaningOf(String key) {
    if (dicts == null) return null;
    final k = normKey(key);
    return toNames
        ? (dicts.names.entries[k] ?? dicts.names.entries[key])
        : (dicts.userDict.entries[k] ?? dicts.userDict.entries[key]);
  }

  String? dictMeaningOf(String key) {
    if (dicts == null) return null;
    final k = normKey(key);
    final exact =
        dicts.userDict.entries[k] ??
        dicts.userDict.entries[key] ??
        dicts.names.entries[k] ??
        dicts.names.entries[key] ??
        dicts.vietPhrase.entries[k] ??
        dicts.vietPhrase.entries[key];
    if (exact != null && exact.trim().isNotEmpty) return exact;
    if (toNames) return exact;
    return _composeDefaultMeaning(dicts, key, k, mode, settings);
  }
  final existing = initialMeaning ?? dictMeaningOf(word);

  final holder = _EntryFieldControllers();
  final translation = ref.read(translationControllerProvider);
  final impactSource = translation.tokens.isEmpty
      ? translation.sourceText
      : translation.tokens.map((token) => token.source).join();
  String? baseValueOf(String key) {
    if (dicts == null) return null;
    final k = normKey(key);
    if (toNames) {
      return _layerValue(dicts.searchLayers, 'names', k) ??
          _layerValue(dicts.searchLayers, 'names', key);
    }
    return dicts.names.entries[k] ??
        dicts.names.entries[key] ??
        dicts.vietPhrase.entries[k] ??
        dicts.vietPhrase.entries[key];
  }

  String? currentValueOf(String key) {
    if (dicts == null) return null;
    final k = normKey(key);
    return toNames
        ? (_layerValue(dicts.searchLayers, 'userNames', k) ??
              _layerValue(dicts.searchLayers, 'userNames', key))
        : (dicts.userDict.entries[k] ?? dicts.userDict.entries[key]);
  }

  final glossaryDir = settings.glossaryDir;
  final glossaryLang = GlossaryService.langFor(mode);
  final glossaryService = ref.read(glossaryServiceProvider);
  final userGlossaryService = ref.read(userGlossaryServiceProvider);
  final canUpdateGlossary =
      !toNames &&
      (glossaryService.hasGlossaryFor(mode) ||
          userGlossaryService.hasGlossaryFor(mode));
  holder.autoUpdateGlossaryNotifier.value = settings.autoUpdateGlossaryOnSave;
  holder.notifyOnGlossaryUpdateNotifier.value =
      settings.notifyOnGlossaryAutoUpdate;

  final glossaryCallbacks = canUpdateGlossary
      ? _buildGlossaryActionCallbacks(ref: ref, holder: holder, mode: mode)
      : null;

  final resolvedTitle =
      title ?? (toNames ? 'Thêm vào Names' : 'Sửa nghĩa trong UserDict');

  final saved = await showAppDialog<String>(
    context: context,
    icon: toNames ? Icons.badge_outlined : Icons.edit_note,
    accentColor: toNames ? const Color(0xFF00897B) : const Color(0xFFEF6C00),
    title: resolvedTitle,
    description: toNames
        ? 'Tên riêng được ưu tiên khi dịch và chỉ lưu trên máy này.'
        : 'Mục UserDict được ưu tiên cao nhất khi dịch.',
    width: 700,
    content: _EntryFields(
      holder: holder,
      initialKey: word,
      initialMeaning: existing ?? '',
      hanVietOf: (key) => dicts == null
          ? null
          : (hanVietReadingOf(dicts, normKey(key)) ??
                hanVietReadingOf(dicts, key)),
      readingOf: (key) => dicts == null
          ? null
          : entryPronunciationOf(
              dicts,
              key,
              mode,
              sudachiMode: settings.sudachiReadings,
              trad2simp: trad2SimpOf(ref),
            ),
      meaningForKey: dictMeaningOf,
      meaningHelper: 'Dùng dấu / để ngăn cách nhiều nghĩa.',
      mode: mode,
      sourceText: impactSource,
      baseValueOf: baseValueOf,
      currentValueOf: currentValueOf,
      currentLayerLabel: toNames ? 'UserNames hiện tại' : 'UserDict hiện tại',
      glossaryDir: canUpdateGlossary ? glossaryDir : null,
      onAutoUpdateChanged: (val) =>
          ref.read(settingsProvider.notifier).setAutoUpdateGlossaryOnSave(val),
      onNotifyOnUpdateChanged: (val) => ref
          .read(settingsProvider.notifier)
          .setNotifyOnGlossaryAutoUpdate(val),
      onAddToGlossary: glossaryCallbacks?.onAddToGlossary,
      onUpdateFromVietPhrase: glossaryCallbacks?.onUpdateFromVietPhrase,
      onEditGlossary: glossaryCallbacks?.onEditGlossary,
      onEditUserGlossary: glossaryCallbacks?.onEditUserGlossary,
    ),
    actionsBuilder: (dialogContext) => [
      // Từ nguồn và trạng thái Glossary đổi khi người dùng gõ →
      // cập nhật để nút Xóa từ bám theo key hiện tại.
      ListenableBuilder(
        listenable: Listenable.merge([
          holder.glossaryTermNotifier,
          holder.keyNotifier,
        ]),
        builder: (_, _) {
          final glossaryTerm = holder.glossaryTermNotifier.value;
          final currentKey = holder.keyNotifier.value.trim();
          final existsInGlossary = glossaryTerm != null;
          final canDelete = toNames
              ? targetDictHasEntry(currentKey)
              : (currentValueOf(currentKey) != null || existsInGlossary);

          if (!canDelete) return const SizedBox.shrink();

          return TextButton.icon(
            icon: const Icon(
              Icons.delete_outline,
              size: 18,
              color: Colors.red,
            ),
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            label: const Text(
              'Xóa từ',
              style: TextStyle(color: Colors.red),
            ),
          );
        },
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, 'cancel'),
        child: const Text('Hủy'),
      ),
      ListenableBuilder(
        listenable: Listenable.merge([
          holder.canSave,
          holder.hasChanges,
          holder.keyNotifier,
        ]),
        builder: (_, _) {
          final currentKey = holder.keyNotifier.value.trim();
          final exists = targetDictHasEntry(currentKey);
          // Khi sửa entry đã có: phải có thay đổi mới cho lưu.
          // Khi thêm entry mới: cho lưu ngay nếu nội dung hợp lệ.
          final canSave = holder.canSave.value &&
              (!exists || holder.hasChanges.value);
          return FilledButton.icon(
            icon: Icon(exists ? Icons.save_outlined : Icons.add_circle_outline),
            onPressed: canSave
                ? () => Navigator.pop(dialogContext, 'save')
                : null,
            label: Text(exists ? 'Lưu từ' : 'Thêm từ'),
          );
        },
      ),
    ],
  );

  if (saved == 'delete') {
    final targetKey = holder.keyText.trim().isNotEmpty
        ? holder.keyText.trim()
        : word;
    final hasGlobalGlossary = !toNames &&
        canUpdateGlossary &&
        (await glossaryService.find(mode, targetKey, forceReload: true)) !=
            null;
    final hasUserGlossary = !toNames &&
        canUpdateGlossary &&
        (await userGlossaryService.find(mode, targetKey, forceReload: true)) !=
            null;
    final inGlossary = hasGlobalGlossary || hasUserGlossary;
    final inDict = toNames
        ? targetDictHasEntry(targetKey)
        : currentValueOf(targetKey) != null;

    holder.disposeAfterRouteAnimation();

    if (!context.mounted) return;
    if (!inDict && !inGlossary) return;

    final dictLabel = toNames ? 'Names' : 'UserDict';

    final deleteScope = await _showDeleteConfirmationDialog(
      context: context,
      word: targetKey,
      dictionaryName: dictLabel,
      glossaryLang: glossaryLang,
      inSharedDict: inDict,
      inGlossary: inGlossary,
      isShared: false,
    );

    if (deleteScope == null || !context.mounted) return;

    final paths = await ref.read(appPathsProvider.future);
    final service = UserDictService(paths);
    final messages = <String>[];

    if (deleteScope == DeleteScope.vietPhraseOnly ||
        deleteScope == DeleteScope.both) {
      try {
        final isBase = toNames && baseValueOf(targetKey) != null;
        final removed = toNames
            ? await service.removeUserName(targetKey, isBase: isBase)
            : await service.removeUserDict(targetKey);
        if (removed) {
          messages.add('Đã xóa khỏi $dictLabel.');
        }
      } catch (_) {}
    }

    if (!toNames &&
        (deleteScope == DeleteScope.glossaryOnly ||
            deleteScope == DeleteScope.both)) {
      if (hasGlobalGlossary) {
        try {
          await glossaryService.removeAll(mode, [targetKey]);
          notifyGlossaryChanged(ref, mode);
          messages.add('Đã xóa khỏi Global Glossary $glossaryLang.');
        } catch (_) {
          messages.add('Không xóa được khỏi Global Glossary $glossaryLang.');
        }
      }
      if (hasUserGlossary) {
        try {
          await userGlossaryService.remove(mode, targetKey);
          messages.add('Đã xóa khỏi User Glossary $glossaryLang.');
        } catch (_) {
          messages.add('Không xóa được khỏi User Glossary $glossaryLang.');
        }
      }
    }

    await ref.read(dictionariesProvider.notifier).reload();
    final latestTranslation = ref.read(translationControllerProvider);
    if (latestTranslation.sourceText.isNotEmpty) {
      ref
          .read(translationControllerProvider.notifier)
          .translate(latestTranslation.sourceText);
    }
    ref.read(lookupControllerProvider.notifier).refreshCurrent();

    if (!context.mounted) return;

    if (messages.isNotEmpty) {
      final text = messages.join('\n');
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
    return;
  }

  // Đọc giá trị ngay khi dialog vừa đóng — controller vẫn sống trong lúc
  // animation thoát; _EntryFields tự dispose khi widget unmount.
  final key = saved == 'save' ? holder.keyText.trim() : '';
  final meaning = saved == 'save' ? holder.meaningText.trim() : '';
  final autoUpdateGlossary = holder.autoUpdateGlossaryNotifier.value;
  final notifyOnGlossaryUpdate = holder.notifyOnGlossaryUpdateNotifier.value;
  final glossarySavedAtMeaning = holder.glossarySavedAtMeaning;
  holder.disposeAfterRouteAnimation();
  if (saved != 'save') return;
  if (key.isEmpty || meaning.isEmpty) return;
  final isAdd = !targetDictHasEntry(key);
  final currentInDict = targetDictMeaningOf(key);
  if (!isAdd && key == word.trim() && meaning == (currentInDict ?? '').trim()) {
    return;
  }

  final paths = await ref.read(appPathsProvider.future);
  final service = UserDictService(paths);
  if (toNames) {
    await service.upsertUserName(key, meaning);
  } else {
    await service.upsertUserDict(key, meaning);
  }

  final glossaryResult = await _autoUpdateGlossaryOnSave(
    ref: ref,
    mode: mode,
    key: key,
    meaning: meaning,
    canUpdateGlossary: canUpdateGlossary,
    autoUpdateGlossary: autoUpdateGlossary,
    glossarySavedAtMeaning: glossarySavedAtMeaning,
    glossaryService: glossaryService,
    userGlossaryService: userGlossaryService,
  );

  await ref.read(dictionariesProvider.notifier).reload();
  final latestTranslation = ref.read(translationControllerProvider);
  if (latestTranslation.sourceText.isNotEmpty) {
    ref
        .read(translationControllerProvider.notifier)
        .translate(latestTranslation.sourceText);
  }
  ref.read(lookupControllerProvider.notifier).refreshCurrent();

  if (context.mounted) {
    final dictLabel = toNames ? 'Names' : 'UserDict';
    final actionWord = isAdd ? 'thêm' : 'lưu';
    final baseMsg = 'Đã $actionWord vào $dictLabel.';
    final glossaryPart = glossaryResult.updated && notifyOnGlossaryUpdate
        ? '\nĐã tự động cập nhật Global Glossary $glossaryLang: $key → ${glossaryResult.target}'
        : '';
    final errorPart = glossaryResult.errors.isEmpty
        ? ''
        : '\n${glossaryResult.errors.join('\n')}';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$baseMsg$glossaryPart$errorPart'),
        ),
      );
  }
}


/// Dialog sửa trực tiếp VietPhrase/Lạc Việt cục bộ của admin.
/// Mục đã sửa chỉ lên server khi admin bấm Update trong Cài đặt.
Future<void> showSharedEntryEditDialog(
  BuildContext context,
  WidgetRef ref, {
  required String word,
  required SharedDictionaryKind kind,
  String? title,
}) async {
  final isVietPhrase = kind == SharedDictionaryKind.vietPhrase;
  final dictionaryName = isVietPhrase ? 'VietPhrase' : 'Lạc Việt';
  final dicts = ref.read(dictionariesProvider).valueOrNull;
  final mode = ref.read(currentModeProvider);
  final settings = ref.read(settingsProvider);
  String normKey(String key) => lookupKeyOf(ref, key);
  bool dictHasEntry(String key) {
    if (dicts == null) return false;
    final k = normKey(key);
    final val = isVietPhrase
        ? (dicts.vietPhrase.entries[k] ?? dicts.vietPhrase.entries[key])
        : (dicts.lacViet.entries[k] ?? dicts.lacViet.entries[key]);
    return val != null && val.trim().isNotEmpty;
  }

  String? targetDictMeaningOf(String key) {
    if (dicts == null) return null;
    final k = normKey(key);
    return isVietPhrase
        ? (dicts.vietPhrase.entries[k] ?? dicts.vietPhrase.entries[key])
        : (dicts.lacViet.entries[k] ?? dicts.lacViet.entries[key]);
  }

  String? sharedMeaningOf(String key) {
    if (dicts == null) return null;
    final k = normKey(key);
    if (isVietPhrase) {
      final vp = dicts.vietPhrase.entries[k] ?? dicts.vietPhrase.entries[key];
      if (vp != null && vp.trim().isNotEmpty) return vp;
      return _composeDefaultMeaning(dicts, key, k, mode, settings);
    }
    final lacViet = dicts.lacViet.entries[k] ?? dicts.lacViet.entries[key];
    if (lacViet != null && lacViet.trim().isNotEmpty) return lacViet;
    final vp = dicts.vietPhrase.entries[k] ?? dicts.vietPhrase.entries[key];
    if (vp != null && vp.trim().isNotEmpty) {
      return convertVietPhraseToLacVietFormat(vp);
    }
    return lacViet;
  }

  final existing = sharedMeaningOf(word);
  final holder = _EntryFieldControllers();
  final translation = ref.read(translationControllerProvider);
  final sourceText = translation.tokens.isEmpty
      ? translation.sourceText
      : translation.tokens.map((token) => token.source).join();
  final baseLayerId = isVietPhrase ? 'vietPhrase' : 'lacViet';
  final sharedLayerId = isVietPhrase ? 'sharedVietPhrase' : 'sharedLacViet';

  final glossaryDir = settings.glossaryDir;
  final glossaryLang = GlossaryService.langFor(mode);
  final glossaryService = ref.read(glossaryServiceProvider);
  final userGlossaryService = ref.read(userGlossaryServiceProvider);
  final canUpdateGlossary =
      isVietPhrase &&
      (glossaryService.hasGlossaryFor(mode) ||
          userGlossaryService.hasGlossaryFor(mode));
  holder.autoUpdateGlossaryNotifier.value = settings.autoUpdateGlossaryOnSave;
  holder.notifyOnGlossaryUpdateNotifier.value =
      settings.notifyOnGlossaryAutoUpdate;

  final glossaryCallbacks = canUpdateGlossary
      ? _buildGlossaryActionCallbacks(ref: ref, holder: holder, mode: mode)
      : null;

  final isInitialAdd = !dictHasEntry(word);
  final resolvedTitle = title ??
      (isInitialAdd
          ? 'Thêm vào $dictionaryName'
          : 'Sửa vào $dictionaryName');

  final saved = await showAppDialog<String>(
    context: context,
    icon: Icons.edit_note,
    accentColor: const Color(0xFF00838F),
    title: resolvedTitle,
    description:
        'Lưu cục bộ trước; bấm Update trong Cài đặt để gửi lên server.',
    width: isVietPhrase ? 760 : 700,
    content: _EntryFields(
      holder: holder,
      initialKey: word,
      initialMeaning: existing ?? '',
      hanVietOf: (key) => dicts == null
          ? null
          : (hanVietReadingOf(dicts, normKey(key)) ??
                hanVietReadingOf(dicts, key)),
      readingOf: (key) => dicts == null
          ? null
          : entryPronunciationOf(
              dicts,
              key,
              mode,
              sudachiMode: settings.sudachiReadings,
              trad2simp: trad2SimpOf(ref),
            ),
      meaningForKey: sharedMeaningOf,
      vietPhraseFormat: isVietPhrase,
      lacVietFormat: !isVietPhrase,
      meaningHelper: isVietPhrase
          ? null
          : 'Xuống dòng thật sẽ lưu thành \\n\\t; dấu / tự đổi thành "; ".',
      mode: mode,
      sourceText: sourceText,
      baseValueOf: (key) {
        if (dicts == null) return null;
        final k = normKey(key);
        final base = _layerValue(dicts.searchLayers, baseLayerId, k) ??
            _layerValue(dicts.searchLayers, baseLayerId, key);
        if (!isVietPhrase && (base == null || base.isEmpty)) {
          final vpBase = _layerValue(dicts.searchLayers, 'vietPhrase', k) ??
              _layerValue(dicts.searchLayers, 'vietPhrase', key);
          if (vpBase != null && vpBase.isNotEmpty) {
            return convertVietPhraseToLacVietFormat(vpBase);
          }
        }
        return base;
      },
      currentValueOf: (key) => dicts == null
          ? null
          : (_layerValue(dicts.searchLayers, sharedLayerId, normKey(key)) ??
                _layerValue(dicts.searchLayers, sharedLayerId, key)),
      currentLayerLabel: '$dictionaryName chung hiện tại',
      glossaryDir: isVietPhrase ? glossaryDir : null,
      onAutoUpdateChanged: (val) =>
          ref.read(settingsProvider.notifier).setAutoUpdateGlossaryOnSave(val),
      onNotifyOnUpdateChanged: (val) => ref
          .read(settingsProvider.notifier)
          .setNotifyOnGlossaryAutoUpdate(val),
      onAddToGlossary: glossaryCallbacks?.onAddToGlossary,
      onUpdateFromVietPhrase: glossaryCallbacks?.onUpdateFromVietPhrase,
      onEditGlossary: glossaryCallbacks?.onEditGlossary,
      onEditUserGlossary: glossaryCallbacks?.onEditUserGlossary,
    ),
    actionsBuilder: (dialogContext) => [
      // Từ nguồn và trạng thái Glossary đổi khi người dùng gõ →
      // cập nhật để nút Xóa từ bám theo key hiện tại.
      ListenableBuilder(
        listenable: Listenable.merge([
          holder.glossaryTermNotifier,
          holder.keyNotifier,
        ]),
        builder: (_, _) {
          final glossaryTerm = holder.glossaryTermNotifier.value;
          final currentKey = holder.keyNotifier.value.trim();
          final existsInGlossary = glossaryTerm != null;
          final canDelete = isVietPhrase
              ? (dictHasEntry(currentKey) || existsInGlossary)
              : dictHasEntry(currentKey);

          if (!canDelete) return const SizedBox.shrink();

          return TextButton.icon(
            icon: const Icon(
              Icons.delete_outline,
              size: 18,
              color: Colors.red,
            ),
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            label: const Text(
              'Xóa từ',
              style: TextStyle(color: Colors.red),
            ),
          );
        },
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, 'cancel'),
        child: const Text('Hủy'),
      ),
      ListenableBuilder(
        listenable: Listenable.merge([
          holder.canSave,
          holder.hasChanges,
          holder.keyNotifier,
        ]),
        builder: (_, _) {
          final currentKey = holder.keyNotifier.value.trim();
          final exists = dictHasEntry(currentKey);
          // Khi sửa entry đã có: phải có thay đổi mới cho lưu.
          // Khi thêm entry mới: cho lưu ngay nếu nội dung hợp lệ.
          final canSave = holder.canSave.value &&
              (!exists || holder.hasChanges.value);
          return FilledButton.icon(
            icon: Icon(exists ? Icons.save_outlined : Icons.add_circle_outline),
            onPressed: canSave
                ? () => Navigator.pop(dialogContext, 'save')
                : null,
            label: Text(exists ? 'Lưu từ' : 'Thêm từ'),
          );
        },
      ),
    ],
  );

  if (saved == 'delete') {
    final targetKey = holder.keyText.trim().isNotEmpty
        ? holder.keyText.trim()
        : word;
    final hasGlobalGlossary =
        canUpdateGlossary &&
        (await glossaryService.find(mode, targetKey, forceReload: true)) !=
            null;
    final hasUserGlossary =
        canUpdateGlossary &&
        (await userGlossaryService.find(mode, targetKey, forceReload: true)) !=
            null;
    final inGlossary = hasGlobalGlossary || hasUserGlossary;
    final inSharedDict = dictHasEntry(targetKey);

    holder.disposeAfterRouteAnimation();

    if (!context.mounted) return;

    final deleteScope = await _showDeleteConfirmationDialog(
      context: context,
      word: targetKey,
      dictionaryName: dictionaryName,
      glossaryLang: glossaryLang,
      inSharedDict: inSharedDict,
      inGlossary: inGlossary,
    );

    if (deleteScope == null || !context.mounted) return;

    final messages = <String>[];

    if (deleteScope == DeleteScope.vietPhraseOnly ||
        deleteScope == DeleteScope.both) {
      try {
        await ref
            .read(dictionarySyncProvider.notifier)
            .stageLocalDelete(mode: mode, kind: kind, source: targetKey);
        final syncMsg = ref.read(dictionarySyncProvider).message;
        messages.add(syncMsg ?? 'Đã xóa khỏi $dictionaryName chung.');
      } catch (_) {}
    }

    if (deleteScope == DeleteScope.glossaryOnly ||
        deleteScope == DeleteScope.both) {
      if (hasGlobalGlossary) {
        try {
          await glossaryService.removeAll(mode, [targetKey]);
          notifyGlossaryChanged(ref, mode);
          messages.add('Đã xóa khỏi Global Glossary $glossaryLang.');
        } catch (_) {
          messages.add('Không xóa được khỏi Global Glossary $glossaryLang.');
        }
      }
      if (hasUserGlossary) {
        try {
          await userGlossaryService.remove(mode, targetKey);
          messages.add('Đã xóa khỏi User Glossary $glossaryLang.');
        } catch (_) {
          messages.add('Không xóa được khỏi User Glossary $glossaryLang.');
        }
      }
    }

    if (!context.mounted) return;

    if (messages.isNotEmpty) {
      final text = messages.join('\n');
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
    return;
  }

  final key = saved == 'save' ? holder.keyText.trim() : '';
  final meaning = saved == 'save' ? holder.meaningText.trim() : '';
  final autoUpdateGlossary = holder.autoUpdateGlossaryNotifier.value;
  final notifyOnGlossaryUpdate = holder.notifyOnGlossaryUpdateNotifier.value;
  final glossarySavedAtMeaning = holder.glossarySavedAtMeaning;
  holder.disposeAfterRouteAnimation();
  if (saved != 'save') return;
  if (key.isEmpty || meaning.isEmpty) return;
  final isAdd = !dictHasEntry(key);
  final currentInDict = targetDictMeaningOf(key);
  if (!isAdd && key == word.trim() && meaning == (currentInDict ?? '').trim()) {
    return;
  }

  try {
    await ref.read(dictionarySyncProvider.notifier).stageLocalEdit(
      mode: mode,
      kind: kind,
      source: key,
      target: meaning,
    );
  } catch (_) {
    // Controller giữ thông báo lỗi đã ánh xạ cho UI.
    return;
  }

  final glossaryResult = await _autoUpdateGlossaryOnSave(
    ref: ref,
    mode: mode,
    key: key,
    meaning: meaning,
    canUpdateGlossary: canUpdateGlossary,
    autoUpdateGlossary: autoUpdateGlossary,
    glossarySavedAtMeaning: glossarySavedAtMeaning,
    glossaryService: glossaryService,
    userGlossaryService: userGlossaryService,
  );

  if (!context.mounted) return;
  final actionWord = isAdd ? 'thêm' : 'lưu';
  final baseMsg =
      'Đã $actionWord vào $dictionaryName. Bấm Update trong Cài đặt để gửi lên server.';
  final lang = GlossaryService.langFor(mode);
  final glossaryPart = glossaryResult.updated && notifyOnGlossaryUpdate
      ? '\nĐã tự động cập nhật Global Glossary $lang: $key → ${glossaryResult.target}'
      : '';
  final errorPart = glossaryResult.errors.isEmpty
      ? ''
      : '\n${glossaryResult.errors.join('\n')}';

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('$baseMsg$glossaryPart$errorPart'),
      ),
    );
}

({
  void Function(BuildContext context) onAddToGlossary,
  void Function(BuildContext context) onUpdateFromVietPhrase,
  void Function(BuildContext context, GlossaryTerm term) onEditGlossary,
  void Function(BuildContext context, GlossaryTerm term) onEditUserGlossary,
}) _buildGlossaryActionCallbacks({
  required WidgetRef ref,
  required _EntryFieldControllers holder,
  required TranslationMode mode,
}) {
  // Bug #34 fix: guard against re-entrant opens (widget rebuild mid-tap can
  // cause the button to be re-created, losing the first gesture and requiring
  // a second tap to actually open the dialog).
  var openingGlossaryDialog = false;

  Future<void> openUpdateDialog(BuildContext fieldContext) async {
    if (openingGlossaryDialog) return;
    openingGlossaryDialog = true;
    try {
      final meaning = holder.meaningText.trim();
      final source = holder.keyText.trim();
      bool? savedToUser;
      final updatedTerm = await showGlossaryUpdateDialog(
        fieldContext,
        ref,
        source: source,
        meaning: meaning,
        mode: mode,
        onSaved: (_, {required isUserGlossary}) => savedToUser = isUserGlossary,
      );
      if (updatedTerm != null) {
        holder.updateGlossaryTerm?.call(updatedTerm, isUserGlossary: savedToUser);
      }
    } finally {
      openingGlossaryDialog = false;
    }
  }

  Future<void> openEditDialog(
    BuildContext fieldContext,
    GlossaryTerm term, {
    required bool isUserGlossary,
  }) async {
    final updatedTerm = await showGlossaryEditDialog(
      fieldContext,
      ref,
      term: term,
      mode: mode,
      isUserGlossary: isUserGlossary,
    );
    if (updatedTerm != null) {
      holder.updateGlossaryTerm?.call(
        updatedTerm,
        isUserGlossary: isUserGlossary,
      );
    }
  }

  return (
    onAddToGlossary: openUpdateDialog,
    onUpdateFromVietPhrase: openUpdateDialog,
    onEditGlossary: (ctx, term) =>
        openEditDialog(ctx, term, isUserGlossary: false),
    onEditUserGlossary: (ctx, term) =>
        openEditDialog(ctx, term, isUserGlossary: true),
  );
}

Future<({bool updated, String? target, List<String> errors})>
_autoUpdateGlossaryOnSave({
  required WidgetRef ref,
  required TranslationMode mode,
  required String key,
  required String meaning,
  required bool canUpdateGlossary,
  required bool autoUpdateGlossary,
  required String? glossarySavedAtMeaning,
  required GlossaryService glossaryService,
  required UserGlossaryService userGlossaryService,
}) async {
  if (!canUpdateGlossary ||
      !autoUpdateGlossary ||
      (glossarySavedAtMeaning != null &&
          (glossarySavedAtMeaning.isEmpty ||
              glossarySavedAtMeaning == meaning))) {
    return (updated: false, target: null, errors: const <String>[]);
  }

  final lang = GlossaryService.langFor(mode);
  final target = glossaryTargetOf(meaning);
  var updated = false;
  String? newTarget;
  final errors = <String>[];

  try {
    final userTerm = await userGlossaryService.find(
      mode,
      key,
      forceReload: true,
    );
    if (userTerm != null && userTerm.target.trim() != target.trim()) {
      await userGlossaryService.upsert(mode, source: key, target: target);
      updated = true;
      newTarget = target;
    }
  } catch (_) {
    errors.add('Không tự động cập nhật được User Glossary $lang.');
  }

  try {
    final globalTerm = await glossaryService.find(mode, key, forceReload: true);
    if (globalTerm != null && globalTerm.target.trim() != target.trim()) {
      await glossaryService.upsert(mode, source: key, target: target);
      updated = true;
      newTarget = target;
      notifyGlossaryChanged(ref, mode);
    }
  } catch (_) {
    errors.add('Không tự động cập nhật được Global Glossary $lang.');
  }

  return (updated: updated, target: newTarget, errors: errors);
}

enum DeleteScope { vietPhraseOnly, glossaryOnly, both }

Future<DeleteScope?> _showDeleteConfirmationDialog({
  required BuildContext context,
  required String word,
  required String dictionaryName,
  required String glossaryLang,
  required bool inSharedDict,
  required bool inGlossary,
  bool isShared = true,
}) async {
  DeleteScope selectedScope = (inSharedDict && inGlossary)
      ? DeleteScope.both
      : (inSharedDict ? DeleteScope.vietPhraseOnly : DeleteScope.glossaryOnly);

  return showAppDialog<DeleteScope>(
    context: context,
    icon: Icons.delete_forever_outlined,
    accentColor: Colors.red,
    title: 'Xác nhận xóa từ "$word"',
    description: 'Chọn phạm vi bạn muốn xóa đối với từ này:',
    width: 520,
    content: StatefulBuilder(
      builder: (context, setState) {
        final scheme = Theme.of(context).colorScheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (inSharedDict && inGlossary) ...[
              RadioListTile<DeleteScope>(
                value: DeleteScope.both,
                groupValue: selectedScope,
                onChanged: (val) => setState(() => selectedScope = val!),
                activeColor: Colors.red,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(
                  'Xóa cả hai ($dictionaryName & Glossary)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  isShared
                      ? 'Xóa khỏi cả $dictionaryName chung và Global Glossary $glossaryLang.'
                      : 'Xóa khỏi cả $dictionaryName và Global Glossary $glossaryLang.',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const Divider(height: 1),
            ],
            if (inSharedDict) ...[
              RadioListTile<DeleteScope>(
                value: DeleteScope.vietPhraseOnly,
                groupValue: selectedScope,
                onChanged: (val) => setState(() => selectedScope = val!),
                activeColor: Colors.red,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(
                  inGlossary
                      ? 'Chỉ xóa $dictionaryName'
                      : 'Xóa khỏi $dictionaryName',
                  style: TextStyle(
                    fontWeight: inGlossary
                        ? FontWeight.normal
                        : FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  isShared
                      ? 'Xóa khỏi từ điển $dictionaryName chung (xếp hàng chờ Update).'
                      : 'Xóa khỏi $dictionaryName trên máy này.',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (inGlossary) const Divider(height: 1),
            ],
            if (inGlossary) ...[
              RadioListTile<DeleteScope>(
                value: DeleteScope.glossaryOnly,
                groupValue: selectedScope,
                onChanged: (val) => setState(() => selectedScope = val!),
                activeColor: Colors.red,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(
                  inSharedDict ? 'Chỉ xóa Glossary' : 'Xóa khỏi Glossary',
                  style: TextStyle(
                    fontWeight: inSharedDict
                        ? FontWeight.normal
                        : FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'Xóa khỏi file Global Glossary $glossaryLang.',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    ),
    actionsBuilder: (dialogContext) => [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, null),
        child: const Text('Hủy'),
      ),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: Colors.red),
        icon: const Icon(Icons.delete_outline, size: 18),
        onPressed: () => Navigator.pop(dialogContext, selectedScope),
        label: const Text('Xác nhận xóa'),
      ),
    ],
  );
}

/// Cầu nối đọc text sau khi dialog đóng mà không cần giữ tham chiếu controller.
/// `_EntryFields` cập nhật liên tục để giá trị còn đúng cả sau khi controller
/// đã bị dispose theo vòng đời widget.
class _EntryFieldControllers {
  String keyText = '';
  String meaningText = '';
  String? glossarySavedAtMeaning;
  final ValueNotifier<bool> canSave = ValueNotifier(false);
  final ValueNotifier<bool> hasChanges = ValueNotifier(false);
  final ValueNotifier<GlossaryTerm?> glossaryTermNotifier = ValueNotifier(null);
  final ValueNotifier<String> keyNotifier = ValueNotifier('');
  final ValueNotifier<bool> autoUpdateGlossaryNotifier = ValueNotifier(true);
  final ValueNotifier<bool> notifyOnGlossaryUpdateNotifier = ValueNotifier(
    true,
  );

  /// Cập nhật trực tiếp mục glossary trong `_EntryFields` ngay lập tức (0ms).
  void Function(GlossaryTerm? term, {bool? isUserGlossary})? updateGlossaryTerm;

  void disposeAfterRouteAnimation() {
    // showDialog hoàn tất Future trước khi reverse animation unmount toàn bộ
    // action; trì hoãn để ValueListenableBuilder không remove listener khỏi
    // notifier đã dispose (cùng vòng đời với controller của _EntryFields).
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      canSave.dispose();
      hasChanges.dispose();
      glossaryTermNotifier.dispose();
      keyNotifier.dispose();
      autoUpdateGlossaryNotifier.dispose();
      notifyOnGlossaryUpdateNotifier.dispose();
    });
  }
}

/// Nội dung dialog sửa entry: sở hữu và dispose controller theo vòng đời widget
/// (dispose chạy khi element unmount — SAU khi animation thoát kết thúc), tránh
/// crash "used after being disposed" khi TextField rebuild trong lúc dialog
/// đang animate đóng.
class _EntryFields extends StatefulWidget {
  const _EntryFields({
    required this.holder,
    required this.initialKey,
    required this.initialMeaning,
    required this.mode,
    required this.sourceText,
    required this.baseValueOf,
    required this.currentValueOf,
    required this.currentLayerLabel,
    this.hanVietOf,
    this.readingOf,
    this.meaningForKey,
    this.vietPhraseFormat = false,
    this.lacVietFormat = false,
    this.meaningHelper,
    this.glossaryDir,
    this.onAutoUpdateChanged,
    this.onNotifyOnUpdateChanged,
    this.onAddToGlossary,
    this.onUpdateFromVietPhrase,
    this.onEditGlossary,
    this.onEditUserGlossary,
  });

  final _EntryFieldControllers holder;
  final String initialKey;
  final String initialMeaning;
  final TranslationMode mode;
  final String sourceText;
  final String? Function(String key) baseValueOf;
  final String? Function(String key) currentValueOf;
  final String currentLayerLabel;

  /// Âm Hán Việt của key đang gõ; null (hoặc trả null) thì không hiện dòng này.
  final String? Function(String key)? hanVietOf;

  /// Phát âm của key đang gõ; null (hoặc trả null) thì không hiện phần này.
  final String? Function(String key)? readingOf;

  /// Value thô của key trong từ điển đang sửa. Gõ lại ô Từ nguồn thì ô Nghĩa
  /// nạp lại theo key mới (chỉ khi người dùng chưa tự sửa ô Nghĩa).
  final String? Function(String key)? meaningForKey;

  /// VietPhrase được sửa theo từng nghĩa + từ loại, rồi encode về value một
  /// dòng khi preview/lưu.
  final bool vietPhraseFormat;

  /// Value LacViet nằm gọn 1 dòng với literal `\n`, `\t`: hiển thị bản đã
  /// unescape cho dễ sửa, escape lại (kèm `/` → `; `) trước khi lưu.
  final bool lacVietFormat;
  final String? meaningHelper;
  final String? glossaryDir;
  final ValueChanged<bool>? onAutoUpdateChanged;
  final ValueChanged<bool>? onNotifyOnUpdateChanged;

  /// Thêm từ nguồn và nghĩa hiện tại vào glossary khi chưa có.
  final void Function(BuildContext context)? onAddToGlossary;

  /// Cập nhật mục glossary theo nghĩa VietPhrase hiện tại trong dialog.
  final void Function(BuildContext context)? onUpdateFromVietPhrase;

  /// Mở dialog sửa riêng nghĩa bên glossary (chỉ dialog VietPhrase truyền).
  /// Nút hiện khi mục đã có trong glossary.
  final void Function(BuildContext context, GlossaryTerm term)? onEditGlossary;
  final void Function(BuildContext context, GlossaryTerm term)? onEditUserGlossary;

  @override
  State<_EntryFields> createState() => _EntryFieldsState();
}

class _EntryFieldsState extends State<_EntryFields> {
  late final TextEditingController _keyController;
  TextEditingController? _meaningController;
  final List<_VietPhraseMeaningRowData> _meaningRows = [];
  var _nextMeaningRowId = 0;
  bool _hasInvalidVietPhraseRows = false;

  /// Key mà ô Nghĩa đang hiển thị, cùng value đã encode lúc nạp: lệch nhau
  /// nghĩa là người dùng đã tự sửa → không nạp đè khi đổi Từ nguồn.
  String _meaningSourceKey = '';
  String _loadedMeaning = '';

  /// Chỉ tự focus ô Nghĩa 1 lúc mở dialog; nạp lại theo key mới không được
  /// cướp con trỏ khỏi ô Từ nguồn đang gõ.
  bool _autofocusFirstMeaning = true;
  late EntryImpact _impact;
  String? _hanViet;
  String? _reading;
  GlossaryTerm? _glossaryTerm;
  GlossaryTerm? _userGlossaryTerm;
  GlossaryTerm? _globalGlossaryTerm;
  bool _isCheckingGlossary = false;
  String? _lastGlossaryKey;
  bool _hasGlossaryFile = false;
  late final String _glossaryLang;
  int _glossaryCheckSeq = 0;

  /// Initial values for change detection — save button stays inactive until
  /// the user actually modifies key or meaning.
  String _initialKeyTrimmed = '';
  String _initialEncodedMeaning = '';

  @override
  void initState() {
    super.initState();
    _glossaryLang = GlossaryService.langFor(widget.mode);
    final dir = widget.glossaryDir;
    if (dir != null && dir.trim().isNotEmpty) {
      _hasGlossaryFile = GlossaryService(dir).hasGlossaryFor(widget.mode) ||
          UserGlossaryService(dir).hasGlossaryFor(widget.mode);
    }
    _keyController = TextEditingController(text: widget.initialKey)
      ..addListener(_onKeyChanged);
    if (widget.vietPhraseFormat) {
      _meaningRows.addAll(_buildMeaningRows(widget.initialMeaning));
    } else {
      _meaningController = TextEditingController(
        text: widget.lacVietFormat
            ? unescapeLacViet(widget.initialMeaning)
            : widget.initialMeaning,
      )..addListener(_sync);
    }
    _meaningSourceKey = widget.initialKey.trim();
    widget.holder.updateGlossaryTerm = _updateGlossaryTermDirectly;
    // Khởi tạo trước _sync() để tránh LateInitializationError khi _sync()
    // truy cập các field này. Giá trị _initialEncodedMeaning sẽ được ghi đè
    // bằng giá trị đúng sau _sync().
    _initialKeyTrimmed = widget.initialKey.trim();
    _initialEncodedMeaning = '';
    _sync();
    _loadedMeaning = _encodedMeaning();
    _initialEncodedMeaning = _loadedMeaning;
  }

  /// Đổi Từ nguồn → nạp lại Nghĩa của key mới trước khi tính lại phần còn lại.
  void _onKeyChanged() {
    _reloadMeaningForKey();
    _sync();
  }

  void _reloadMeaningForKey() {
    final lookup = widget.meaningForKey;
    if (lookup == null) return;
    final key = _keyController.text.trim();
    if (key == _meaningSourceKey) return;
    // Người dùng đã tự sửa ô Nghĩa: giữ nguyên phần đang gõ dở.
    if (_encodedMeaning() != _loadedMeaning) return;

    _meaningSourceKey = key;
    final raw = key.isEmpty ? '' : (lookup(key) ?? '');
    _autofocusFirstMeaning = false;
    if (widget.vietPhraseFormat) {
      final old = List.of(_meaningRows);
      _meaningRows
        ..clear()
        ..addAll(_buildMeaningRows(raw));
      _retireRows(old);
    } else {
      _meaningController!.value = TextEditingValue(
        text: widget.lacVietFormat ? unescapeLacViet(raw) : raw,
      );
    }
    _loadedMeaning = _encodedMeaning();
  }

  final List<_VietPhraseMeaningRowData> _retiredRows = [];

  void _retireRows(Iterable<_VietPhraseMeaningRowData> rows) {
    for (final row in rows) {
      row.controller.removeListener(_sync);
      _retiredRows.add(row);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _disposeRetiredRows());
  }

  void _disposeRetiredRows() {
    if (_retiredRows.isEmpty) return;
    final rows = List.of(_retiredRows);
    _retiredRows.clear();
    for (final row in rows) {
      row.dispose();
    }
  }

  List<_VietPhraseMeaningRowData> _buildMeaningRows(String raw) {
    final meanings = parseVietPhraseValue(raw);
    if (meanings.isEmpty) {
      return [_newMeaningRow(const VietPhraseMeaning(text: ''))];
    }
    return meanings.map(_newMeaningRow).toList();
  }

  String _encodedMeaning() => widget.vietPhraseFormat
      ? encodeVietPhraseValue(
          _meaningRows.map(
            (row) => VietPhraseMeaning(
              text: row.controller.text,
              partOfSpeech: row.partOfSpeech,
            ),
          ),
        )
      : widget.lacVietFormat
      ? escapeLacVietMeaning(_meaningController!.text)
      : _meaningController!.text;

  void _sync() {
    widget.holder.keyText = _keyController.text;
    widget.holder.keyNotifier.value = _keyController.text;
    final meaning = _encodedMeaning();
    _hasInvalidVietPhraseRows =
        widget.vietPhraseFormat &&
        _meaningRows.any((row) {
          final text = row.controller.text.trim();
          return text.isEmpty || text.contains('\n') || text.contains('\r');
        });
    widget.holder.meaningText = meaning;
    final key = _keyController.text.trim();
    _hanViet = key.isEmpty ? null : widget.hanVietOf?.call(key);
    _reading = key.isEmpty ? null : widget.readingOf?.call(key);
    _impact = previewEntryImpact(
      rawKey: _keyController.text,
      rawMeaning: meaning,
      sourceText: widget.sourceText,
      mode: widget.mode,
      baseValue: widget.baseValueOf(key),
      currentLayerValue: widget.currentValueOf(key),
    );
    widget.holder.canSave.value = _impact.canSave && !_hasInvalidVietPhraseRows;
    widget.holder.hasChanges.value =
        key != _initialKeyTrimmed || meaning != _initialEncodedMeaning;
    _checkGlossaryIfNeeded(key);
    if (mounted) setState(() {});
  }

  _VietPhraseMeaningRowData _newMeaningRow(VietPhraseMeaning meaning) {
    final row = _VietPhraseMeaningRowData(
      id: _nextMeaningRowId++,
      text: meaning.text,
      partOfSpeech: meaning.partOfSpeech,
    );
    row.controller.addListener(_sync);
    return row;
  }

  void _addMeaning() {
    _meaningRows.add(_newMeaningRow(const VietPhraseMeaning(text: '')));
    _sync();
  }

  void _removeMeaning(_VietPhraseMeaningRowData row) {
    if (_meaningRows.length == 1) return;
    _meaningRows.remove(row);
    _retireRows([row]);
    _sync();
  }

  void _changePartOfSpeech(
    _VietPhraseMeaningRowData row,
    VietPhrasePartOfSpeech? partOfSpeech,
  ) {
    if (partOfSpeech == null) return;
    row.partOfSpeech = partOfSpeech;
    _sync();
  }

  void _updateGlossaryTermDirectly(
    GlossaryTerm? term, {
    bool? isUserGlossary,
  }) {
    _glossaryCheckSeq++;
    _lastGlossaryKey = _keyController.text.trim();
    if (mounted) {
      setState(() {
        if (term == null) {
          if (isUserGlossary == true) {
            _userGlossaryTerm = null;
          } else if (isUserGlossary == false) {
            _globalGlossaryTerm = null;
          } else {
            _userGlossaryTerm = null;
            _globalGlossaryTerm = null;
          }
        } else if (isUserGlossary == true) {
          _userGlossaryTerm = term;
        } else if (isUserGlossary == false) {
          _globalGlossaryTerm = term;
        } else if (_userGlossaryTerm != null && _globalGlossaryTerm == null) {
          _userGlossaryTerm = term;
        } else {
          _globalGlossaryTerm = term;
        }
        _glossaryTerm = _userGlossaryTerm ?? _globalGlossaryTerm ?? term;
        _isCheckingGlossary = false;
      });
      _refreshGlossaryTermsAfterDirectUpdate();
    } else {
      _glossaryTerm = term;
    }
    widget.holder.glossaryTermNotifier.value = _glossaryTerm;
    widget.holder.glossarySavedAtMeaning =
        term == null ? null : widget.holder.meaningText.trim();
  }

  Future<void> _refreshGlossaryTermsAfterDirectUpdate() async {
    final dir = widget.glossaryDir;
    final key = _keyController.text.trim();
    if (dir == null || key.isEmpty) return;
    final seq = ++_glossaryCheckSeq;
    final service = GlossaryService(dir);
    final userService = UserGlossaryService(dir);
    try {
      final results = await Future.wait([
        service.find(widget.mode, key, forceReload: true),
        userService.find(widget.mode, key, forceReload: true),
      ]);
      if (!mounted || seq != _glossaryCheckSeq || _keyController.text.trim() != key) return;
      final globalTerm = results[0];
      final userTerm = results[1];
      // Bug #34 fix: if the disk read returns null for both (filesystem race after
      // write), keep the existing _glossaryTerm so the "Thêm vào Glossary" button
      // doesn't reappear immediately after a successful save.
      final refreshed = userTerm ?? globalTerm ?? _glossaryTerm;
      setState(() {
        _globalGlossaryTerm = globalTerm ?? _globalGlossaryTerm;
        _userGlossaryTerm = userTerm ?? _userGlossaryTerm;
        _glossaryTerm = refreshed;
      });
      widget.holder.glossaryTermNotifier.value = _glossaryTerm;
    } catch (_) {}
  }

  Future<void> _checkGlossaryIfNeeded(String key) async {
    final dir = widget.glossaryDir;
    if (dir == null || key == _lastGlossaryKey) return;
    widget.holder.glossarySavedAtMeaning = null;
    _lastGlossaryKey = key;
    final hasGlossary = _hasGlossaryFile ||
        (dir.trim().isNotEmpty &&
            (GlossaryService(dir).hasGlossaryFor(widget.mode) ||
                UserGlossaryService(dir).hasGlossaryFor(widget.mode)));
    if (hasGlossary) {
      _hasGlossaryFile = true;
    }
    if (!hasGlossary || key.isEmpty) {
      _glossaryTerm = null;
      _userGlossaryTerm = null;
      _globalGlossaryTerm = null;
      _isCheckingGlossary = false;
      widget.holder.glossaryTermNotifier.value = null;
      return;
    }

    final seq = ++_glossaryCheckSeq;
    _isCheckingGlossary = true;
    final service = GlossaryService(dir);
    final userService = UserGlossaryService(dir);
    final mode = widget.mode;

    try {
      final results = await Future.wait([
        service.find(mode, key),
        userService.find(mode, key),
      ]);
      final globalTerm = results[0];
      final userTerm = results[1];
      if (!mounted || seq != _glossaryCheckSeq || _keyController.text.trim() != key) return;
      setState(() {
        _globalGlossaryTerm = globalTerm;
        _userGlossaryTerm = userTerm;
        _glossaryTerm = userTerm ?? globalTerm;
        _isCheckingGlossary = false;
      });
      widget.holder.glossaryTermNotifier.value = _glossaryTerm;
    } catch (_) {
      if (!mounted || seq != _glossaryCheckSeq) return;
      _lastGlossaryKey = null;
      setState(() {
        _globalGlossaryTerm = null;
        _userGlossaryTerm = null;
        _glossaryTerm = null;
        _isCheckingGlossary = false;
      });
      widget.holder.glossaryTermNotifier.value = null;
    }
  }

  @override
  void dispose() {
    widget.holder.updateGlossaryTerm = null;
    _keyController.dispose();
    _meaningController?.dispose();
    _disposeRetiredRows();
    for (final row in _meaningRows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _keyController,
          decoration: const InputDecoration(labelText: 'Từ nguồn'),
        ),
        if (_hanViet != null || _reading != null)
          _HanVietRow(
            hanViet: _hanViet,
            reading: _reading,
          ),
        const SizedBox(height: 12),
        if (widget.vietPhraseFormat)
          _VietPhraseMeaningEditor(
            rows: _meaningRows,
            hasInvalidRows: _hasInvalidVietPhraseRows,
            autofocusFirst: _autofocusFirstMeaning,
            onAdd: _addMeaning,
            onRemove: _removeMeaning,
            onPartOfSpeechChanged: _changePartOfSpeech,
          )
        else
          TextField(
            controller: _meaningController,
            decoration: InputDecoration(
              labelText: 'Nghĩa',
              helperText: widget.meaningHelper,
              alignLabelWithHint: widget.lacVietFormat,
            ),
            keyboardType: TextInputType.multiline,
            minLines: widget.lacVietFormat ? 3 : 1,
            maxLines: widget.lacVietFormat ? 8 : 5,
            inputFormatters: widget.lacVietFormat
                ? null
                : [FilteringTextInputFormatter.deny(RegExp(r'[\r\n]'))],
            autofocus: true,
          ),
        const SizedBox(height: 16),
        if (widget.glossaryDir != null) ...[
          ValueListenableBuilder<bool>(
            valueListenable: widget.holder.autoUpdateGlossaryNotifier,
            builder: (_, autoUpdate, _) {
              return ValueListenableBuilder<bool>(
                valueListenable: widget.holder.notifyOnGlossaryUpdateNotifier,
                builder: (_, notifyOnUpdate, _) {
                  final term = _glossaryTerm;
                  final onEditGlossary = widget.onEditGlossary;
                  final onEditUserGlossary = widget.onEditUserGlossary;
                  final onUpdateFromVietPhrase = widget.onUpdateFromVietPhrase;
                  final onAddToGlossary = widget.onAddToGlossary;
                  return _GlossaryStatusCard(
                    hasGlossaryFile: _hasGlossaryFile,
                    glossaryLang: _glossaryLang,
                    term: term,
                    userTerm: _userGlossaryTerm,
                    globalTerm: _globalGlossaryTerm,
                    isChecking: _isCheckingGlossary,
                    autoUpdate: autoUpdate,
                    onAutoUpdateChanged: (val) {
                      widget.holder.autoUpdateGlossaryNotifier.value = val;
                      widget.onAutoUpdateChanged?.call(val);
                    },
                    notifyOnUpdate: notifyOnUpdate,
                    onNotifyOnUpdateChanged: (val) {
                      widget.holder.notifyOnGlossaryUpdateNotifier.value = val;
                      widget.onNotifyOnUpdateChanged?.call(val);
                    },
                    onAddToGlossary:
                        onAddToGlossary == null || term != null
                            ? null
                            : () => onAddToGlossary(context),
                    onUpdateFromVietPhrase:
                        onUpdateFromVietPhrase == null || term == null
                            ? null
                            : () => onUpdateFromVietPhrase(context),
                    onEditGlossary: onEditGlossary == null
                        ? null
                        : (gTerm) => onEditGlossary(context, gTerm),
                    onEditUserGlossary: onEditUserGlossary == null
                        ? null
                        : (uTerm) => onEditUserGlossary(context, uTerm),
                  );
                },
              );
            },
          ),
        ],
        _EntryImpactPreview(
          impact: _impact,
          currentLayerLabel: widget.currentLayerLabel,
        ),
      ],
    );
  }
}

class _VietPhraseMeaningRowData {
  _VietPhraseMeaningRowData({
    required this.id,
    required String text,
    required this.partOfSpeech,
  }) : controller = TextEditingController(text: text);

  final int id;
  final TextEditingController controller;
  VietPhrasePartOfSpeech partOfSpeech;

  void dispose() => controller.dispose();
}

Color _tierColor(int index, ColorScheme scheme) {
  switch (index % 5) {
    case 0:
      return scheme.primary;
    case 1:
      return const Color(0xFF00897B); // Teal / Emerald
    case 2:
      return const Color(0xFFE65100); // Amber / Deep Orange
    case 3:
      return const Color(0xFF7B1FA2); // Purple / Violet
    case 4:
      return const Color(0xFFC2185B); // Rose
    default:
      return scheme.primary;
  }
}

class _VietPhraseMeaningEditor extends StatelessWidget {
  const _VietPhraseMeaningEditor({
    required this.rows,
    required this.hasInvalidRows,
    required this.autofocusFirst,
    required this.onAdd,
    required this.onRemove,
    required this.onPartOfSpeechChanged,
  });

  final List<_VietPhraseMeaningRowData> rows;
  final bool hasInvalidRows;
  final bool autofocusFirst;
  final VoidCallback onAdd;
  final ValueChanged<_VietPhraseMeaningRowData> onRemove;
  final void Function(
    _VietPhraseMeaningRowData row,
    VietPhrasePartOfSpeech? partOfSpeech,
  )
  onPartOfSpeechChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final nextNumber = rows.length + 1;
    final nextColor = _tierColor(rows.length, scheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          _MeaningRow(
            key: ObjectKey(rows[i]),
            index: i,
            row: rows[i],
            autofocus: autofocusFirst && i == 0,
            canRemove: rows.length > 1,
            onRemove: () => onRemove(rows[i]),
            onPartOfSpeechChanged: (value) =>
                onPartOfSpeechChanged(rows[i], value),
          ),
          if (i + 1 < rows.length) const SizedBox(height: 10),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const ValueKey('add-vietphrase-meaning'),
            icon: Icon(Icons.add_rounded, size: 18, color: nextColor),
            style: OutlinedButton.styleFrom(
              foregroundColor: nextColor,
              side: BorderSide(color: nextColor.withValues(alpha: 0.5)),
            ),
            onPressed: onAdd,
            label: Text(
              'Thêm nghĩa $nextNumber',
              style: TextStyle(fontWeight: FontWeight.w600, color: nextColor),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: hasInvalidRows
                ? scheme.errorContainer.withValues(alpha: 0.25)
                : scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: hasInvalidRows
                  ? scheme.error.withValues(alpha: 0.4)
                  : scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                hasInvalidRows
                    ? Icons.error_outline_rounded
                    : Icons.info_outline_rounded,
                size: 16,
                color: hasInvalidRows ? scheme.error : scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasInvalidRows
                      ? 'Mỗi tầng nghĩa phải có nội dung và không chứa ký tự xuống dòng.'
                      : 'Dùng dấu / cho các cách dịch trong cùng một tầng. Từ loại mặc định là “Không phân loại”; marker tầng và từ loại sẽ được lưu tự động.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: hasInvalidRows
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MeaningRow extends StatefulWidget {
  const _MeaningRow({
    super.key,
    required this.index,
    required this.row,
    required this.autofocus,
    required this.canRemove,
    required this.onRemove,
    required this.onPartOfSpeechChanged,
  });

  final int index;
  final _VietPhraseMeaningRowData row;
  final bool autofocus;
  final bool canRemove;
  final VoidCallback onRemove;
  final ValueChanged<VietPhrasePartOfSpeech?> onPartOfSpeechChanged;

  @override
  State<_MeaningRow> createState() => _MeaningRowState();
}

class _MeaningRowState extends State<_MeaningRow> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() {
        _isFocused = _focusNode.hasFocus;
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final number = widget.index + 1;
    final tierColor = _tierColor(widget.index, scheme);
    final isFirst = number == 1;

    return Focus(
      focusNode: _focusNode,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _isFocused
              ? tierColor.withValues(alpha: 0.12)
              : (isFirst
                  ? scheme.primaryContainer.withValues(alpha: 0.20)
                  : tierColor.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _isFocused
                ? tierColor.withValues(alpha: 0.85)
                : (isFirst
                    ? scheme.primary.withValues(alpha: 0.45)
                    : tierColor.withValues(alpha: 0.30)),
            width: _isFocused ? 2.0 : (isFirst ? 1.5 : 1.0),
          ),
          boxShadow: _isFocused
              ? [
                  BoxShadow(
                    color: tierColor.withValues(alpha: 0.20),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tierColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: tierColor.withValues(alpha: 0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: ValueKey('vietphrase-meaning-${widget.row.id}'),
                controller: widget.row.controller,
                keyboardType: TextInputType.multiline,
                minLines: 1,
                maxLines: 5,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
                ],
                decoration: InputDecoration(
                  labelText: number == 1 ? 'Nghĩa' : 'Nghĩa $number',
                  hintText: 'Cách dịch 1/cách dịch 2',
                  alignLabelWithHint: true,
                  labelStyle: TextStyle(
                    color: tierColor,
                    fontWeight: FontWeight.w600,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: tierColor, width: 2),
                  ),
                ),
                autofocus: widget.autofocus,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 140,
              child: DropdownButtonFormField<VietPhrasePartOfSpeech>(
                key: ValueKey('vietphrase-pos-${widget.row.id}'),
                initialValue: widget.row.partOfSpeech,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Từ loại',
                  labelStyle: TextStyle(
                    color: tierColor,
                    fontWeight: FontWeight.w500,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: tierColor, width: 2),
                  ),
                ),
                items: [
                  for (final partOfSpeech in VietPhrasePartOfSpeech.values)
                    DropdownMenuItem(
                      value: partOfSpeech,
                      child: Text(
                        partOfSpeech == VietPhrasePartOfSpeech.none
                            ? partOfSpeech.label
                            : '${partOfSpeech.label} (${partOfSpeech.code})',
                        style: TextStyle(
                          fontWeight: partOfSpeech == VietPhrasePartOfSpeech.none
                              ? FontWeight.normal
                              : FontWeight.w600,
                          color: partOfSpeech == VietPhrasePartOfSpeech.none
                              ? null
                              : tierColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: widget.onPartOfSpeechChanged,
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              color: scheme.error,
              tooltip: 'Xóa nghĩa $number',
              onPressed: widget.canRemove ? widget.onRemove : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Âm Hán Việt và phát âm của từ nguồn, cập nhật theo ô Từ nguồn.
class _HanVietRow extends StatelessWidget {
  const _HanVietRow({this.hanViet, this.reading});

  final String? hanViet;
  final String? reading;

  @override
  Widget build(BuildContext context) {
    if (hanViet == null && reading == null) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 4,
        children: [
          if (hanViet != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(Icons.translate, size: 15, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Hán Việt: ',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                SelectableText(
                  hanViet!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
          if (reading != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  Icons.record_voice_over_outlined,
                  size: 15,
                  color: scheme.secondary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Phát âm: ',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                SelectableText(
                  reading!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.secondary,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _GlossaryStatusCard extends StatelessWidget {
  const _GlossaryStatusCard({
    required this.hasGlossaryFile,
    required this.glossaryLang,
    required this.term,
    this.userTerm,
    this.globalTerm,
    required this.isChecking,
    required this.autoUpdate,
    required this.onAutoUpdateChanged,
    required this.notifyOnUpdate,
    required this.onNotifyOnUpdateChanged,
    this.onAddToGlossary,
    this.onUpdateFromVietPhrase,
    this.onEditGlossary,
    this.onEditUserGlossary,
  });

  final bool hasGlossaryFile;
  final String glossaryLang;
  final GlossaryTerm? term;
  final GlossaryTerm? userTerm;
  final GlossaryTerm? globalTerm;
  final bool isChecking;
  final bool autoUpdate;
  final ValueChanged<bool> onAutoUpdateChanged;
  final bool notifyOnUpdate;
  final ValueChanged<bool> onNotifyOnUpdateChanged;

  /// Thêm từ nguồn và nghĩa hiện tại vào glossary khi chưa có.
  final VoidCallback? onAddToGlossary;

  /// Cập nhật mục glossary theo nghĩa VietPhrase hiện tại.
  final VoidCallback? onUpdateFromVietPhrase;

  /// Sửa riêng nghĩa bên Global Glossary.
  final void Function(GlossaryTerm term)? onEditGlossary;

  /// Sửa riêng nghĩa bên User Glossary.
  final void Function(GlossaryTerm term)? onEditUserGlossary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const accentColor = Color(0xFF6A1B9A);
    const userAccentColor = Color(0xFF00897B);

    if (!hasGlossaryFile) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(Icons.menu_book_outlined, size: 18, color: scheme.outline),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Glossary $glossaryLang: Chưa trỏ thư mục Glossary trong Cài đặt',
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }

    final uTerm = userTerm;
    final gTerm = globalTerm ?? (uTerm == null ? term : null);
    final hasUser = uTerm != null;
    final hasGlobal = gTerm != null;
    final exists = hasUser || hasGlobal;
    final hasBoth = hasUser && hasGlobal;
    final cardAccent = hasUser ? userAccentColor : accentColor;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: exists
            ? cardAccent.withValues(alpha: 0.08)
            : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: exists
              ? cardAccent.withValues(alpha: 0.4)
              : scheme.outlineVariant,
          width: exists ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                exists
                    ? Icons.check_circle_rounded
                    : Icons.help_outline_rounded,
                size: 20,
                color: exists ? cardAccent : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                'Trạng thái Glossary $glossaryLang',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: exists ? cardAccent : scheme.onSurface,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: exists
                      ? (hasBoth
                          ? userAccentColor
                          : (hasUser ? userAccentColor : accentColor))
                      : scheme.onSurfaceVariant.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isChecking
                      ? 'Đang kiểm tra...'
                      : (hasBoth
                            ? 'CẢ 2 GLOSSARY'
                            : (hasUser
                                  ? 'USER GLOSSARY'
                                  : (hasGlobal
                                        ? 'ĐÃ CÓ TRONG GLOSSARY'
                                        : 'CHƯA CÓ TRONG GLOSSARY'))),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: exists ? Colors.white : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (!isChecking && exists) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            if (hasUser) ...[
              _GlossarySectionBlock(
                title: 'User Glossary (Ưu tiên ATB)',
                accentColor: userAccentColor,
                icon: Icons.bookmark_added_outlined,
                term: uTerm,
              ),
            ],
            if (hasBoth) const SizedBox(height: 8),
            if (hasGlobal) ...[
              _GlossarySectionBlock(
                title: 'Global Glossary (Chung)',
                accentColor: accentColor,
                icon: Icons.public,
                term: gTerm,
              ),
            ],
            const SizedBox(height: 6),
            const Divider(height: 1),
            const SizedBox(height: 4),
            InkWell(
              onTap: () => onAutoUpdateChanged(!autoUpdate),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      height: 24,
                      width: 24,
                      child: Checkbox(
                        value: autoUpdate,
                        onChanged: (val) => onAutoUpdateChanged(val ?? false),
                        activeColor: cardAccent,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tự động cập nhật Glossary $glossaryLang khi bấm "Lưu từ"',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (onUpdateFromVietPhrase != null ||
                (onEditUserGlossary != null && hasUser) ||
                (onEditGlossary != null && hasGlobal))
              Padding(
                padding: const EdgeInsets.only(left: 32, top: 4),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (onUpdateFromVietPhrase != null)
                      TextButton.icon(
                        onPressed: onUpdateFromVietPhrase,
                        icon: const Icon(Icons.sync_alt_rounded, size: 18),
                        label: const Text('Cập nhật theo VietPhrase'),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF00838F),
                          backgroundColor:
                              const Color(0xFF00838F).withValues(alpha: 0.08),
                          side: BorderSide(
                            color:
                                const Color(0xFF00838F).withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    if (onEditUserGlossary != null && hasUser)
                      TextButton.icon(
                        onPressed: () => onEditUserGlossary!(uTerm),
                        icon: const Icon(
                          Icons.drive_file_rename_outline,
                          size: 18,
                        ),
                        label: const Text('Sửa User Glossary'),
                        style: TextButton.styleFrom(
                          foregroundColor: userAccentColor,
                          backgroundColor:
                              userAccentColor.withValues(alpha: 0.08),
                          side: BorderSide(
                            color: userAccentColor.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                    if (onEditGlossary != null && hasGlobal)
                      TextButton.icon(
                        onPressed: () => onEditGlossary!(gTerm),
                        icon: const Icon(
                          Icons.drive_file_rename_outline,
                          size: 18,
                        ),
                        label: Text('Sửa nghĩa Glossary $glossaryLang'),
                        style: TextButton.styleFrom(
                          foregroundColor: accentColor,
                          backgroundColor: accentColor.withValues(alpha: 0.08),
                          side: BorderSide(
                            color: accentColor.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (autoUpdate) ...[
              const SizedBox(height: 2),
              Padding(
                padding: const EdgeInsets.only(left: 32),
                child: Row(
                  children: [
                    Text(
                      'Hiển thị thông báo khi tự động cập nhật',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 24,
                      child: Transform.scale(
                        scale: 0.75,
                        child: Switch(
                          value: notifyOnUpdate,
                          onChanged: onNotifyOnUpdateChanged,
                          activeColor: cardAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else if (!isChecking && !exists) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Từ này chưa có trong file Glossary $glossaryLang.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (onAddToGlossary != null) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: onAddToGlossary,
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: Text('Thêm vào Glossary $glossaryLang'),
                    style: TextButton.styleFrom(
                      foregroundColor: accentColor,
                      backgroundColor: accentColor.withValues(alpha: 0.08),
                      side: BorderSide(
                        color: accentColor.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _GlossarySectionBlock extends StatelessWidget {
  const _GlossarySectionBlock({
    required this.title,
    required this.accentColor,
    required this.icon,
    required this.term,
  });

  final String title;
  final Color accentColor;
  final IconData icon;
  final GlossaryTerm term;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accentColor),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _GlossaryInfoRow(
            label: 'Nghĩa (target)',
            value: term.target,
            isBold: true,
          ),
          _GlossaryInfoRow(
            label: 'Người tạo (created_by)',
            value: term.createdBy,
          ),
          if (term.kind.isNotEmpty)
            _GlossaryInfoRow(label: 'Phân loại (kind)', value: term.kind),
          if (term.notes.isNotEmpty)
            _GlossaryInfoRow(label: 'Ghi chú (notes)', value: term.notes),
        ],
      ),
    );
  }
}

class _GlossaryInfoRow extends StatelessWidget {
  const _GlossaryInfoRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryImpactPreview extends StatelessWidget {
  const _EntryImpactPreview({
    required this.impact,
    required this.currentLayerLabel,
  });

  final EntryImpact impact;
  final String currentLayerLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.preview_outlined, color: scheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Preview tác động',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const FeatureHelpButton(
                title: 'Preview tác động trước khi sửa/publish',
                summary:
                    'Kiểm tra phạm vi ảnh hưởng trước khi thay đổi từ điển cá nhân hoặc từ điển chung.',
                accentColor: Color(0xFF00838F),
                points: [
                  'Giá trị base là nghĩa trong bộ từ điển gốc; lớp hiện tại là UserDict/UserNames hoặc shared overlay đang áp dụng.',
                  'Giá trị mới là nội dung sẽ được ghi; số occurrence cho biết key xuất hiện bao nhiêu lần trong văn bản đang mở.',
                  'Key chứa dấu = hoặc xuống dòng và nghĩa xuống dòng sẽ bị chặn vì có thể làm hỏng format từ điển.',
                  'Cảnh báo khoảng trắng đầu/cuối và script không phù hợp với mode Nhật/Trung giúp phát hiện lỗi nhập liệu.',
                  'Với admin, thay đổi được lưu cục bộ trước và chỉ gửi lên server khi bấm Update.',
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  '${impact.occurrences} lần trong văn bản',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _ImpactValue(
            label: 'Giá trị base',
            value: impact.baseValue,
            labelColor: scheme.onSurfaceVariant,
          ),
          _ImpactValue(
            label: currentLayerLabel,
            value: impact.currentLayerValue,
            labelColor: const Color(0xFF0288D1),
            valueColor: const Color(0xFF0288D1),
            isBold: impact.currentLayerValue?.isNotEmpty == true,
          ),
          _ImpactValue(
            label: 'Giá trị mới',
            value: impact.meaning,
            labelColor: const Color(0xFF00897B),
            valueColor: const Color(0xFF00897B),
            isBold: true,
          ),
          for (final error in impact.errors)
            _ImpactNotice(
              icon: Icons.error_outline,
              color: scheme.error,
              text: error,
            ),
          for (final warning in impact.warnings)
            _ImpactNotice(
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFEF6C00),
              text: warning,
            ),
        ],
      ),
    );
  }
}

class _ImpactValue extends StatelessWidget {
  const _ImpactValue({
    required this.label,
    required this.value,
    this.labelColor,
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String? value;
  final Color? labelColor;
  final Color? valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 180,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: labelColor ?? scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value?.isNotEmpty == true ? value! : '—',
              style: TextStyle(
                fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
                color: valueColor ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImpactNotice extends StatelessWidget {
  const _ImpactNotice({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 5),
    child: Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(text, style: TextStyle(color: color)),
        ),
      ],
    ),
  );
}

String? _composeDefaultMeaning(
  LoadedDictionaries dicts,
  String key,
  String normalizedKey,
  TranslationMode mode,
  AppSettings settings,
) {
  return composeVietPhraseMeaning(
        dicts,
        normalizedKey,
        mode: mode,
        algorithm: settings.translationAlgorithm,
        prioritizeNames: settings.prioritizeNames,
        personRuleScope: settings.personRuleScope,
        normalizeHalfwidthKana: settings.normalizeHalfwidthKana,
      ) ??
      (normalizedKey == key
          ? null
          : composeVietPhraseMeaning(
              dicts,
              key,
              mode: mode,
              algorithm: settings.translationAlgorithm,
              prioritizeNames: settings.prioritizeNames,
              personRuleScope: settings.personRuleScope,
              normalizeHalfwidthKana: settings.normalizeHalfwidthKana,
            ));
}

String? _layerValue(
  List<DictionarySearchLayer> layers,
  String layerId,
  String key,
) {
  for (final layer in layers) {
    if (layer.id == layerId) {
      final value = layer.entries[key];
      if (value == SharedDictionaryService.deleteSentinel) return null;
      return value;
    }
  }
  return null;
}
