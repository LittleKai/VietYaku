import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietyaku/features/dictionary/application/dictionaries_provider.dart';
import 'package:vietyaku/features/dictionary/data/dictionary_repository.dart';
import 'package:vietyaku/features/dictionary/domain/dict_type.dart';
import 'package:vietyaku/features/dictionary/domain/phrase_dictionary.dart';
import 'package:vietyaku/features/glossary/application/glossary_service_provider.dart';
import 'package:vietyaku/features/glossary/data/glossary_service.dart';
import 'package:vietyaku/features/glossary/data/user_glossary_service.dart';
import 'package:vietyaku/features/settings/settings_provider.dart';
import 'package:vietyaku/features/translation/application/lookup_controller.dart';
import 'package:vietyaku/features/translation/domain/translation_engine.dart';
import 'package:vietyaku/features/translation/presentation/lacviet_panel.dart';

class _FakeDictsNotifier extends DictionariesNotifier {
  _FakeDictsNotifier(this.loaded);
  final LoadedDictionaries loaded;

  @override
  Future<LoadedDictionaries> build() async => loaded;
}

LoadedDictionaries _dicts() {
  PhraseDictionary d(DictType t, Map<String, String> e) => PhraseDictionary(t, e);
  return LoadedDictionaries(
    userDict: d(DictType.userDict, const {}),
    names: d(DictType.names, const {}),
    vietPhrase: d(DictType.vietPhrase, const {
      '中枢魔导器': 'ma đạo khí trung khu',
      '中枢': 'đầu mối',
    }),
    lacViet: d(DictType.lacViet, const {'中枢': 'trung khu'}),
    chinesePhienAm: d(DictType.chinesePhienAm, const {}),
    pronouns: d(DictType.pronouns, const {}),
    babylon: d(DictType.babylon, const {}),
    thieuChuu: d(DictType.thieuChuu, const {}),
    cedict: d(DictType.cedict, const {}),
    chinesePhienAmEnglish: d(DictType.chinesePhienAmEnglish, const {}),
    jaVi: d(DictType.jaVi, const {}),
    zhVi: d(DictType.zhVi, const {}),
    aiDict: d(DictType.aiDict, const {
      '中枢魔导器': '<<AI Dịch>>\n{"meaning":"thiết bị ma đạo trung tâm"}',
      '中枢': '<<AI Dịch>>\n{"meaning":"đầu mối"}',
    }),
    aiEntries: d(DictType.aiEntries, const {}),
    stats: const {},
  );
}

void main() {
  late Directory tempDir;

  setUp(() {
    GlossaryService.clearCache();
    UserGlossaryService.clearCache();
    tempDir = Directory.systemTemp.createTempSync('lacviet_glossary_badge_');
  });

  tearDown(() {
    GlossaryService.clearCache();
    UserGlossaryService.clearCache();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<ProviderContainer> createContainer({
    List<Map<String, dynamic>> globalTerms = const [],
    List<Map<String, dynamic>> userTerms = const [],
  }) async {
    final cnDir = Directory(p.join(tempDir.path, 'CN'))..createSync(recursive: true);
    if (globalTerms.isNotEmpty) {
      File(p.join(cnDir.path, GlossaryService.globalGlossaryFileName))
          .writeAsStringSync(jsonEncode({'terms': globalTerms}));
    }
    if (userTerms.isNotEmpty) {
      File(p.join(cnDir.path, UserGlossaryService.userGlossaryFileName))
          .writeAsStringSync(jsonEncode({'terms': userTerms}));
    }

    SharedPreferences.setMockInitialValues({
      'defaultMode': TranslationMode.chinese.name,
      'glossary.dir': tempDir.path,
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        dictionariesProvider.overrideWith(() => _FakeDictsNotifier(_dicts())),
      ],
    );
    addTearDown(container.dispose);
    await container.read(dictionariesProvider.future);
    return container;
  }

  testWidgets('Hiện icon/huy hiệu Glossary khi từ đang tra có trong Global Glossary', (
    tester,
  ) async {
    final container = await createContainer(
      globalTerms: const [
        {'source': '中枢魔导器', 'target': 'Thiết bị ma đạo trung tâm'},
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: LacVietPanel())),
      ),
    );

    await tester.runAsync(() async {
      container.read(lookupControllerProvider.notifier).lookup('中枢魔导器');
      await container.read(
        glossaryEntryStatusProvider((
          mode: TranslationMode.chinese,
          word: '中枢魔导器',
        )).future,
      );
    });
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.text('Glossary'), findsOneWidget);

    // Từ không có trong Glossary thì không hiện badge.
    await tester.runAsync(() async {
      container.read(lookupControllerProvider.notifier).lookup('中枢');
      await container.read(
        glossaryEntryStatusProvider((
          mode: TranslationMode.chinese,
          word: '中枢',
        )).future,
      );
    });
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu_book_rounded), findsNothing);
    expect(find.text('Glossary'), findsNothing);
  });

  testWidgets('Hiện huy hiệu User Glossary khi từ có trong User Glossary', (
    tester,
  ) async {
    final container = await createContainer(
      userTerms: const [
        {'source': '中枢魔导器', 'target': 'Ma đạo khí trung tâm'},
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: LacVietPanel())),
      ),
    );

    await tester.runAsync(() async {
      container.read(lookupControllerProvider.notifier).lookup('中枢魔导器');
      await container.read(
        glossaryEntryStatusProvider((
          mode: TranslationMode.chinese,
          word: '中枢魔导器',
        )).future,
      );
    });
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget);
    expect(find.text('User Glossary'), findsOneWidget);
  });
}
