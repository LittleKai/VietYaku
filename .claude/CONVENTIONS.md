# Project Conventions — VietYaku

**Last Updated:** 2026-12-22

> Chỉ ghi quy ước có ví dụ thật trong repo. Quy ước nào linter/formatter/type-check
> đã cưỡng chế được thì cấu hình công cụ và XOÁ dòng ở đây — xem bảng cuối file.
> Quyết định thiết kế đã chốt: `.claude/DESIGN_DECISIONS.md`. Luật verify: `CLAUDE.md` §VERIFY.

---

## 📁 File & Folder Naming

### Files
- Widgets/screens: theo vai trò — `*_screen.dart`, `*_pane.dart`, `*_panel.dart`, `*_dialog.dart`, `*_button.dart`
- Providers/controllers: `*_provider.dart`, `*_controller.dart`, `*_service.dart`
- Tests: `<đối tượng>_test.dart`; integration dữ liệu thật: `*_real_data_test.dart` / `translate_flow_test.dart`

### Folders
Feature-first, mỗi feature chia layer:
```
lib/features/<feature>/
├── domain/         # thuần Dart, KHÔNG import Flutter (trừ foundation nếu bất khả kháng)
├── data/           # IO, parse, cache, file system
├── application/    # Riverpod providers, controllers
└── presentation/   # widgets
lib/core/           # dùng chung không thuộc feature (cjk, app_paths, fnv_hash, tts_service)
lib/shared/widgets/ # widget dùng chéo feature
tool/               # script CLI dev (dart run tool/...)
```

---

## 🧩 Component Structure

### Widget pattern
```dart
// Stateless đọc provider:
class TranslateScreen extends ConsumerWidget {
  const TranslateScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) { ... }
}

// Có local state (TextEditingController, Timer, recognizers):
class SourcePane extends ConsumerStatefulWidget {
  const SourcePane({super.key});
  @override
  ConsumerState<SourcePane> createState() => _SourcePaneState();
}
```
- Dispose đầy đủ: `TextEditingController`, `Timer`, `TapGestureRecognizer` (xem `result_pane.dart`).
- Widget private trong cùng file dùng prefix `_` (vd `_ReportCard`).

### Provider pattern (Riverpod manual — KHÔNG codegen)
```dart
class TranslationController extends Notifier<TranslationState> {
  @override
  TranslationState build() => ...;
}
final translationControllerProvider =
    NotifierProvider<TranslationController, TranslationState>(
        TranslationController.new);
```
- State class immutable + `copyWith`.
- `ref.watch` trong `build()`, `ref.read` trong callbacks.
- Rebuild chọn lọc: `ref.watch(provider.select((s) => s.field))`.
- `sharedPreferencesProvider` là `Provider` throw UnimplementedError, override trong `main()`.

---

## 🎨 Code Style

### Import
- `path` import as: `import 'package:path/path.dart' as p;`
  (thứ tự import đã do lint lo — xem bảng cuối file)

### Chuỗi
- Raw string `r'...'` cho chuỗi có `\n\t` literal (không cưỡng chế được bằng lint).

### Comments
- Tiếng Việt, giải thích ràng buộc/quyết định (WHY), không diễn giải code.
- Doc comment `///` cho class/hàm public quan trọng; ghi rõ bất biến (vd "VALUE KHÔNG ĐỔI 1 BYTE").

---

## 📝 Dart Conventions

### Types & modern syntax
- Records cho trả về nhiều giá trị: `(String, int) fixKeySpaces(...)`, named record `({int srcHash, int srcSize, ...})?` cho header.
- Switch expressions / pattern matching destructuring: `final (spaceFixed, removed) = fixKeySpaces(rawKey);`
- Enum thuần cho phân loại (`DictType`, `TokenKind`, `RepairPolicy`, `TranslationMode`) — thứ tự khai báo `DictType` = thứ tự ưu tiên.
- Đo chuỗi CJK: UTF-16 code unit (`codeUnitAt`); helper `codePointAt`/`runeLengthAt` trong `core/cjk.dart` khi cần rune. KHÔNG dùng `characters` package.

### Isolates
- Tác vụ nặng một-kết-quả: `Isolate.run(() => ...)` (transfer qua Isolate.exit).
- Cần progress: `Isolate.spawn` + `SendPort.send(double)` cho progress, `Isolate.exit(port, result)` cho kết quả (xem `repair_controller.dart`).
- Hàm chạy trong isolate viết dạng sync thuần (`loadDictionarySync`, `repairFile`) để test không cần isolate.

### File IO
- File từ điển: đọc `readAsString`, strip BOM bằng check `codeUnitAt(0) == 0xFEFF`; ghi UTF-8 BOM CRLF: `'﻿${lines.join('\r\n')}\r\n'`.
- Đường dẫn appdata qua `AppPaths` (core/app_paths.dart), không gọi path_provider rải rác.

---

## 🔤 Naming Conventions

### Variables & Functions
- Boolean: tiền tố `is`/`has`/`from` (`isValid`, `hasResult`, `fromCache`)
- Functions: camelCase, top-level cho pure functions domain (`fixKeySpaces`, `parseEntries`, `extractReading`)
- Event handlers trong widget: `_verb` private (`_translate`, `_openFile`, `_pollClipboard`)
- Provider: `<tên>Provider`; Notifier: `<Tên>Notifier` hoặc `<Tên>Controller` (controller = có action từ UI)

---

## 🧪 Testing

### Test File Naming
`test/<đối_tượng>_test.dart` — nhóm bằng `group()`, tên test tiếng Việt mô tả hành vi.

### Test Structure
```dart
group('repairFile (test case bắt buộc, nguyên văn dữ liệu thật)', () {
  test('覚 悟 → 覚悟', () {
    final r = run('覚 悟=(kakugo)giác ngộ\r\n');
    expect(r.content, '覚悟=(kakugo)giác ngộ\r\n');
  });
});
```
- Integration test dữ liệu thật: hardcode `sourceDir`, `skip: available ? false : 'lý do'` (testWidgets chỉ nhận bool: `skip: !available`).
- Temp files: `Directory.systemTemp.createTempSync('prefix')` + tearDown delete.
- I/O file trong `testWidgets`: dùng API `*Sync` (vd `writeAsStringSync`) hoặc bọc trong `tester.runAsync(() async { ... })`, không `await` trực tiếp `File.*` bất đồng bộ trong FakeAsync zone vì làm treo `flutter_tester` (`test/glossary_sync_test.dart:672`, `test/entry_edit_dialog_test.dart:280`, `test/entry_edit_dialog_test.dart:795`).
- Test context menu (`IconContextMenu` / `AdaptiveTextSelectionToolbar`) hoặc `SelectableText`: luôn đồng bộ `PlatformFeatures.debugIsMobileOverride` với `TargetPlatform` của test (vì `IconContextMenu` đọc `PlatformFeatures.touchPrimary` còn `AdaptiveTextSelectionToolbar` đọc `Theme.of(context).platform` — lệch nhau làm nút bị ép `double.infinity` trong thanh ngang; `lib/shared/widgets/icon_context_menu.dart:38`, `test/touch_context_menu_test.dart:74`, `test/token_text_view_caret_test.dart:279`, `test/token_text_view_caret_test.dart:331`); mở toolbar bằng `editable.toggleToolbar()` thay vì `showToolbar()` (`test/token_text_view_caret_test.dart:305`); cách nhau `pump(Duration(milliseconds: 500))` khi tap liên tiếp dòng kề nhau để tránh bị hiểu nhầm là double-tap (`test/token_text_view_caret_test.dart:247`).
- Widget test cần provider: `ProviderScope(overrides: [sharedPreferencesProvider.overrideWithValue(prefs), appPathsProvider.overrideWith(...)])` + `SharedPreferences.setMockInitialValues({})`.
- Benchmark trong test: `Stopwatch` + `// ignore: avoid_print` khi cần print số liệu.

---

## ✅ Do / ❌ Don't

### Do:
- ✅ Logic domain thuần Dart, tách khỏi Flutter → test được không cần widget.
- ✅ UI text tiếng Việt, tooltip đầy đủ cho icon button (kể cả lý do disable).

### Don't:
- ❌ Không thêm codegen (freezed/riverpod_generator), GoRouter, Dio, SQLite/Isar/Hive;
  không dùng trie/DB cho engine tra — **quyết định đã chốt**, đủ lý do ở
  `.claude/DESIGN_DECISIONS.md`.
- ❌ Không ghi đè file từ điển gốc; không sửa tay `assets/mappings/*.tsv` — sửa build
  script/overrides rồi regenerate (`.claude/PROJECT_SUMMARY.md` §7).
- ❌ Không đổi format `.vydc` mà quên tăng `BinaryCache.version`.

> Luật "chạy gì trước khi kết thúc task" **không** ghi ở đây — một luật một chỗ:
> `CLAUDE.md` § 🧪 VERIFY.

---

## Cưỡng chế bằng công cụ (không cần ghi lại bằng chữ)

| Quy ước | Công cụ cưỡng chế |
|---|---|
| Tên file Dart `snake_case.dart` | lint `file_names` (flutter_lints) |
| `const` constructor · `super.key` trong widget | lint `prefer_const_constructors`, `use_key_in_widget_constructors` |
| Hằng đặt tên lowerCamelCase | lint `constant_identifier_names` |
| Nháy đơn `'...'` | lint `prefer_single_quotes` — **bật trong `analysis_options.yaml`** |
| Thứ tự import: `dart:` → `package:` → tương đối, mỗi nhóm alphabetical | lint `directives_ordering` — **bật trong `analysis_options.yaml`**; `dart fix --apply` sửa tự động |
| Thụt lề 2 space, xuống dòng ~80 cột, trailing comma | `dart format` |
| Kiểu trả về, null-safety | type checker |
| Bất biến VALUE KHÔNG ĐỔI 1 BYTE của repair | `test/repair_pipeline_test.dart` + `dart run tool/export_jp.dart` |
| Invariant theme (nhãn chip resolve theo trạng thái, tương phản) | `test/app_theme_test.dart` |
| Bảng `trad2simp.tsv` không có cặp ngược chiều / quy nhầm | `test/trad2simp_test.dart` |
| Rào chắn nêu trong Bảng bẫy còn tồn tại | `.claude/guard_check.py` — GitHub Actions `.github/workflows/guard.yml` chạy trên mỗi push/PR |

> Thêm được một dòng vào bảng này ⇒ xoá dòng văn xuôi tương ứng ở trên. Đó là
> **cửa ra** của file này: còn viết bằng chữ nghĩa là chưa cưỡng chế được.
