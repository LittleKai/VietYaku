import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform_features.dart';
import '../../dictionary/application/dictionaries_provider.dart';
import '../../dictionary_sync/application/dictionary_sync_controller.dart';
import '../../settings/settings_provider.dart';
import '../../translation/domain/translation_engine.dart';
import '../data/glossary_service.dart';
import '../data/glossary_term_queue.dart';
import '../domain/glossary_term.dart';
import 'user_glossary_service_provider.dart';

/// Kết quả kiểm tra từ đã tồn tại trong Global/User Glossary hay chưa.
typedef GlossaryEntryStatus = ({GlossaryTerm? global, GlossaryTerm? user});

/// Tăng mỗi khi Glossary (Global hoặc User) thay đổi để panel Nghĩa cập nhật badge.
final glossaryEntryRevisionProvider = StateProvider<int>((ref) => 0);

/// Trả về trạng thái tồn tại của `(mode, word)` trong Global & User Glossary.
final glossaryEntryStatusProvider = FutureProvider.autoDispose
    .family<GlossaryEntryStatus, ({TranslationMode mode, String word})>((
      ref,
      arg,
    ) async {
      if (!PlatformFeatures.glossarySync) {
        return (global: null, user: null);
      }
      ref.watch(glossaryEntryRevisionProvider);
      final service = ref.watch(glossaryServiceProvider);
      final userService = ref.watch(userGlossaryServiceProvider);
      final key = arg.word.trim();
      final hasGlobal = service.hasGlossaryFor(arg.mode);
      final hasUser = userService.hasGlossaryFor(arg.mode);
      if (key.isEmpty || (!hasGlobal && !hasUser)) {
        return (global: null, user: null);
      }
      final results = await Future.wait([
        hasGlobal
            ? service.find(arg.mode, key)
            : Future<GlossaryTerm?>.value(null),
        hasUser
            ? userService.find(arg.mode, key)
            : Future<GlossaryTerm?>.value(null),
      ]);
      return (global: results[0], user: results[1]);
    });

/// `GlossaryService` dùng cho MỌI chỗ GHI `Global Glossary.json`.
///
/// Mọi sửa đổi glossary của phiên admin được xếp hàng vào
/// `PendingGlossary_<mode>.txt` và đi lên server cùng lúc bấm Update, để
/// AI_Translation_Bridge trên máy khác kéo về được. Người dùng thường ghi
/// glossary cục bộ như cũ, không xếp hàng gì.
final glossaryServiceProvider = Provider<GlossaryService>((ref) {
  final dir = ref.watch(settingsProvider.select((s) => s.glossaryDir));
  return GlossaryService(
    dir,
    onChanged: (mode, upserts, deletes) async {
      if (!ref.read(dictionarySyncProvider).isAdmin) return;
      final paths = await ref.read(appPathsProvider.future);
      await GlossaryTermQueue(
        paths,
      ).enqueue(mode, upserts: upserts, deletes: deletes);
    },
    onSingleEdit: () async {
      if (!ref.read(dictionarySyncProvider).isAdmin) return;
      // Chỉ sửa lẻ từng từ qua hộp thoại tra từ chính mới tự Update khi đủ
      // ngưỡng (như stageLocalEdit). Mọi thao tác trong màn đồng bộ Glossary ↔
      // VietPhrase (dù 1 hay nhiều mục) dùng upsertAll/removeAll nên chỉ xếp
      // hàng cục bộ, không chặn UI chờ mạng.
      await ref.read(dictionarySyncProvider.notifier).maybeAutoPublish();
    },
  );
});
