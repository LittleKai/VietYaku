# Important Fixed Bugs — VietYaku

**Last Updated:** 2026-11-19

## Mục đích

Lỗi **quan trọng, khó phát hiện, hoặc dễ tái phát**, kèm quy tắc để không lặp lại.
Đặc điểm chung: **không ném exception, không báo lỗi** — chỉ lặng lẽ cho ra kết quả
sai. Đó là lý do chúng đáng được ghi riêng.

Chỉ ghi bẫy khi thoả ít nhất một điều: tác động cao (dữ liệu / build / deploy /
security) · khó phát hiện bằng review thường · dễ tái phát · liên quan tới quyết
định kiến trúc, migration, hay API contract. **Không** ghi lỗi vặt, không dùng làm
changelog, không thêm entry sau mọi task.

---

## 🚪 CỬA RA — file này KHÔNG chỉ được phép dài thêm

Một bẫy chỉ cần nằm ở đây **chừng nào chưa có gì trong code chặn nó**. Khi đã viết
được rào chắn thì văn xuôi hết việc:

> **Bẫy đã có rào chắn ⇒ chuyển phần kể chuyện xuống
> `archive/FIXED_BUGS_guarded.md`, ở lại đúng một dòng trong Bảng bẫy + tên hàm
> rào chắn.**

Vì sao: một luật phải nhắc lại bằng văn xuôi là một luật **không có gì cưỡng chế**.
Chép nó ra nhiều chỗ không làm nó được tuân thủ hơn — viết được cái hàm khiến bỏ
qua nó là không thể mới làm được điều đó.

| Mức | Nghĩa là gì | Văn xuôi ở đâu |
|---|---|---|
| ✅ | **mọi** Do-Not-Repeat của bẫy đã bị một hàm cưỡng chế **và có test tự động mang tên `bug_<N>`** | `archive/` |
| 🔶 | rào chắn lo được một phần, phần còn lại là phán đoán của người | ở lại, rút gọn |
| ❌ | chưa có gì chặn | ở lại, **đủ dài** |

Đừng rút một bẫy chỉ vì code có hàm *liên quan* — phải là hàm **làm cho lỗi đó
không xảy ra được nữa**, và đã chạy thật thấy nó bắt được lỗi.

Ngược lại: thấy một bẫy ❌ mà **viết được** rào chắn thì viết luôn trong task đó rồi
hạ xuống ✅. Đó là cách file này ngắn đi thay vì dài ra.

`.claude/guard_check.py` kiểm mọi hàm nêu ở cột "Rào chắn" còn tồn tại thật — rào
chắn bị xoá mà văn xuôi đã nằm dưới `archive/` là **mất kiến thức lặng lẽ**, nên
phép kiểm này là điều kiện để cửa ra an toàn. Chạy:
`"D:/Dev/conda-envs/py312/python.exe" .claude/guard_check.py`

Ngoại lệ cho bẫy ✅ cũ chưa có test `bug_<N>` nằm trong
`.claude/untested_guards.txt` (mỗi dòng một số nguyên). Danh sách ratchet này chỉ
được giữ nguyên hoặc ngắn dần; bẫy ✅ mới bắt buộc có test `bug_<N>`.

---

## 🚫 KHÔNG ĐƯỢC GHI VÀO ĐÂY

Một dòng sai ở đây được đọc lại ở mọi session và có thể đóng băng thành lý do
để từ chối một cách làm đúng.

| Không ghi | Ghi ở đâu thay thế |
|---|---|
| **Lỗi môi trường** — app chưa mở, cổng bận, timeout tạm thời, sai đường dẫn venv/conda | `README.md` / `SMOKE_TEST_CHECKLIST.md` — ghi **cách sửa**, không ghi triệu chứng |
| **Khẳng định phủ định về công cụ** — "tool X không chạy được Y", "API Z hỏng" (đóng băng thành lời từ chối) | Không ghi. Giới hạn thật thì ghi **điều kiện chính xác** + cách thay thế **đã chạy được** |
| **Lỗi tạm thời tự hết** khi chạy lại trong cùng phiên | Không ghi, trừ khi tìm ra điều kiện tái hiện |
| **Chuỗi thử thất bại viết thành "cách làm khuyến nghị"** | Chỉ ghi cách đã chạy và có bằng chứng kiểm chứng, không kể ngõ cụt |
| **Nhật ký một task; số đo, tên riêng của một dự án/module** | `PROJECT_SUMMARY.md` |
| **Thứ tài liệu khác đã dạy** — đặt tên, quy ước code, checklist bàn giao | `CONVENTIONS.md` · `SMOKE_TEST_CHECKLIST.md` |

**Phép thử một dòng trước khi thêm entry:** bỏ tên dự án, ngày, lời người dùng —
câu luật còn cứu được dự án khác không? Không ⇒ không thuộc file này. Bài học
lặp lại là một luật: sửa câu cũ, không nối `CẬP NHẬT: thực ra...`.

## Bảng bẫy

| # | Bẫy | Rào chắn trong code | Văn xuôi ở đâu |
|---|---|---|---|
| 1 | Alias biến thể Sudachi dựng ngược kanji từ phiên âm katakana (`細工`→`Zaik`) | ✅ `japanese_variant_index.dart::_isAllowedVariant` + `build_sudachi_assets.dart::safeVariant` | `archive/FIXED_BUGS_guarded.md` |
| 2 | Android release mất sạch tính năng mạng — `src/main/AndroidManifest.xml` thiếu `INTERNET` | ✅ `android_manifest_test.dart::manifestPath` | `archive/FIXED_BUGS_guarded.md` |
| 3 | Bôi đen ở ô kết quả sinh key THIẾU token có nghĩa rỗng | ✅ `token_text_view.dart::selectionSourceKey` | `archive/FIXED_BUGS_guarded.md` |
| 4 | Dispose `TextEditingController` ngay sau `await showAppDialog` ⇒ crash | 🔶 một phần: `entry_edit_dialog.dart::disposeAfterRouteAnimation` — chỉ lo `ValueNotifier` | dưới đây |
| 5 | `trad2simp.tsv` quy nhầm chữ VỐN ĐÃ giản thể (子→自, 三→叁…) | ✅ `build_trad2simp.dart::selfCounts` | `archive/FIXED_BUGS_guarded.md` |
| 6 | `trad2simp.tsv` chứa cặp ngược chiều ⇒ dịch Trung tự biến giản thành phồn | ✅ `trad2simp_test.dart::Trad2SimpTable` — chốt `convert(convert(x)) == convert(x)` | `archive/FIXED_BUGS_guarded.md` |
| 7 | `WidgetStateTextStyle` trong `ChipThemeData.labelStyle` làm nhãn chip tàng hình | ✅ `app_theme_test.dart::chipTheme` | `archive/FIXED_BUGS_guarded.md` |
| 8 | `Isolate.run` trong `State` capture cả cây widget | 🔶 một phần: `epub_converter.dart::parseEpubRequest` — chỉ cho EPUB, chỗ khác vẫn tự lo | dưới đây |
| 9 | Dialog action dùng context của widget gọi đã bị deactive | ✅ `app_dialog.dart::actionsBuilder` — API bắt nhận `dialogContext` | `archive/FIXED_BUGS_guarded.md` |
| 10 | OpenCC `JPShinjitaiCharacters.txt` map NGƯỢC chiều tên gọi | 🔶 một phần: `build_simp2jp.dart::shinjitai` — đã đảo, nhưng file OpenCC khác vẫn phải tự kiểm | dưới đây |
| 11 | Riverpod `CircularDependencyError` khi `dictionariesProvider` watch translationController | 🔶 một phần: `translation_controller.dart::currentModeProvider` — Riverpod chỉ assert ở debug | dưới đây |
| 12 | Flutter Windows accessibility_bridge AXTree crash (app tự tắt) | ✅ `app.dart::ExcludeSemantics` | `archive/FIXED_BUGS_guarded.md` |
| 13 | Android APK build fail "Could not close incremental caches" (Kotlin/Windows) | ❌ chưa có — `kotlin.incremental=false` trong `android/gradle.properties`, không phải code app | dưới đây |
| 14 | Chuột phải trong `SelectableText` trên Windows KHÔNG dời caret khi đã focus | 🔶 một phần: `token_text_view.dart::_secondaryTapPosition` — chỉ ở widget này | dưới đây |
| 15 | `SudachiVariants` sinh key thuần hiragana ⇒ chuỗi ngữ pháp bị dịch bậy | ✅ `build_sudachi_assets.dart::safeVariant` + `sudachi_data_test.dart` chốt trên file đã sinh | `archive/FIXED_BUGS_guarded.md` |
| 16 | Click giữa một cụm đã ghép luôn tra từ đầu cụm | 🔶 một phần: `translation_engine.dart::matchAt` — đã TÁI PHẠM một lần (bẫy #18) | dưới đây |
| 17 | Hover tô đỏ trong ô Nguồn lệch vài ký tự so với vị trí chuột | 🔶 một phần: `source_pane.dart::_findRenderEditable` — chỉ ở widget này | dưới đây |
| 18 | Cụm từ điển phụ TÁI PHẠM bẫy "click giữa cụm tra từ đầu cụm" | 🔶 một phần: `secondary_phrase.dart::secondaryPhraseStartingAt` — lớp ghép mới vẫn phải tự áp lại | dưới đây |
| 19 | Tab "VietPhrase một nghĩa" render cả tầng nghĩa ⇒ click active cụm lệch dần | 🔶 một phần: `token_text_view.dart::multiMeaning` — span mới vẫn phải tự đo lại | dưới đây |
| 20 | Alias động Sudachi im lặng không sinh gì cho entry dạng thân từ | 🔶 một phần: `japanese_variant_index.dart::_normalizeGroups` | dưới đây |
| 21 | Từ tra online/AI lưu rồi nhưng click lại không hiện | ✅ `user_dict_service.dart::upsertVietPhraseOverlay` | `archive/FIXED_BUGS_guarded.md` |
| 22 | Xóa từ do AI tạo không mất, người dùng thường xóa gì cũng no-op | ✅ `user_dict_service.dart::removeGeneratedEntry` | `archive/FIXED_BUGS_guarded.md` |
| 23 | Promote nghĩa tra online vào VietPhrase làm bẩn từ điển dịch | ✅ `dict_entry_filter.dart::meaningMatchesWord` + `dict_entry_filter.dart::isWordLikeEntry` + `dict_entry_filter.dart::vietnameseLookupLabels` | `archive/FIXED_BUGS_guarded.md` |
| 24 | Mazii mode Trung trả kết quả từ điển Nhật | ✅ `mazii_api.dart::_hasKanaReading` | `archive/FIXED_BUGS_guarded.md` |
| 25 | Khởi động: nút title bar hiện icon Restore nhưng cửa sổ không maximize | ✅ `window_maximize.dart::ensureWindowMaximized` + `win32_window.cpp::IsZoomed` | `archive/FIXED_BUGS_guarded.md` |
| 26 | Xóa từ khỏi VietPhrase/Lạc Việt không mất từ trong từ điển nạp | ✅ `shared_dictionary_service.dart::deleteSentinel` + `shared_dictionary_service.dart::replayPending` | `archive/FIXED_BUGS_guarded.md` |
| 27 | Sửa từ cùng độ dài trong vòng 1 giây ⇒ cache `.vydc` trả nghĩa CŨ (mtime Windows làm tròn giây) | ✅ `binary_cache.dart::trustsMtime` | `archive/FIXED_BUGS_guarded.md` |
| 28 | Cụm mở đầu bằng ký tự KHÔNG-CJK không bao giờ ghép dù từ điển có đủ (`ＨＢＴＮシリーズ`, `【誓約の魔物】会議`) ⇒ dịch không hiện + dialog sửa nhận sai key | ✅ `translation_engine.dart::_startableMatchAt` | `archive/FIXED_BUGS_guarded.md` |
| 29 | Sửa/cập nhật Glossary trong dialog VietPhrase không phản ánh ngay lập tức (hiện target cũ/chờ đọc đĩa) | 🔶 một phần: `entry_edit_dialog.dart::_updateGlossaryTermDirectly` + `glossary_update_dialog.dart::showGlossaryUpdateDialog` | dưới đây |
| 30 | Hai file từ điển trùng tên ở hai thư mục cha đè chung một cache `.vydc` (`userdata/dictionaries` vs `data/<lang>/generated`) | 🔶 một phần: `app_paths.dart::cacheFileFor` — nhúng hash FNV-1a của thư mục cha | dưới đây |
| 31 | Lưu target Glossary ghi đè nghĩa nháp/tầng nghĩa của dialog VietPhrase hoặc UserDict (và ngược lại khi bấm Lưu từ ngay sau đó) | ✅ `entry_edit_dialog.dart::_updateGlossaryTermDirectly` + `entry_edit_dialog.dart::glossarySavedAtMeaning` + `entry_edit_dialog_test.dart::bug_31` | `archive/FIXED_BUGS_guarded.md` |
| 32 | Scale theme trước khi có geometry ⇒ debug crash, release chỉ đổi bodySmall | ✅ `app_theme.dart::_build` + `app_theme_test.dart::bug_32` | `archive/FIXED_BUGS_guarded.md` |
| 33 | Mở cửa sổ Đồng bộ Glossary bằng `FlutterViewController` thứ 2 trong cùng process ⇒ crash `0xC0000005` trong ANGLE D3D11 (cả Impeller lẫn Skia) | ✅ `flutter_window.cpp::OpenOrActivateGlossarySyncWindow` + `flutter_window.cpp::HandleCopyData` + `windows_runner_test.dart::bug_33` | `archive/FIXED_BUGS_guarded.md` |
| 34 | Nhấn "Thêm vào Glossary" đôi khi không nhận lần đầu, phải bấm lần 2 | ✅ `entry_edit_dialog.dart::_refreshGlossaryTermsAfterDirectUpdate` + `entry_edit_dialog.dart::openUpdateDialog` + `entry_edit_dialog_test.dart::bug_34` | `archive/FIXED_BUGS_guarded.md` |

> Cột 1 phải là **số**, cột 3 phải bắt đầu bằng ✅/🔶/❌ và bọc tên hàm trong dấu
> backtick — `guard_check.py` parse đúng định dạng này.

---

## Fixed Bugs

> Chỉ còn các bẫy mức 🔶 và ❌. Mức ✅ xem `archive/FIXED_BUGS_guarded.md`.

### 2026-08-10 - Disposing `TextEditingController` or `ValueNotifier` in dialog method after `await showAppDialog` causes crash
- **Symptom:** Exception thrown when interacting with dialogs in `glossary_sync_screen.dart`: `A TextEditingController was used after being disposed. Once you have called dispose() on a TextEditingController, it can no longer be used. The relevant error-causing widget was: TextField at glossary_sync_screen.dart:326:15`.
- **Root Cause:** Local `TextEditingController`s and `ValueNotifier`s were created in a helper method, passed into `StatefulBuilder`/`TextField` inside `showAppDialog`, and `.dispose()` was called immediately after `await showAppDialog` returned. Because `showAppDialog` resolves as soon as `Navigator.pop` is invoked, the dialog widget tree (`TextField`) is STILL mounted and rebuilding during the route exit animation. Disposing controllers before element unmount causes `TextField` to access disposed controllers during transition frames.
- **Fix:** Refactored dialog content into `StatefulWidget` classes (`_SingleEditDialogContent`, `_BulkEditDialogContent`, `_ConfirmDeleteDialogContent`) that own `TextEditingController`s in `initState()` and dispose them in `State.dispose()`. `State.dispose()` is executed automatically by Flutter AFTER element unmount and pop animation finish. `ValueNotifier`s are safely disposed via `.disposeAfterRouteAnimation()`.
- **Do Not Repeat:** Never instantiate local `TextEditingController`s outside of a `State` class for dialogs, and never call `.dispose()` on them immediately after `await showAppDialog`. Always let a `StatefulWidget` own and dispose its controllers in `State.dispose()`, or delay disposal until route unmount.
- **Related Files:** `lib/features/glossary/presentation/glossary_sync_screen.dart`, `lib/shared/widgets/entry_edit_dialog.dart`

### 2026-07-20 - `Isolate.run` trong State capture cả cây widget khi chuyển EPUB
- **Symptom:** Chọn EPUB ném `Illegal argument in isolate message`, thông báo lần theo `_EpubConverterScreenState`, `SettingsPage` và `ScrollController` dù dữ liệu đầu vào chỉ là bytes.
- **Root Cause:** Closure khai báo trong phương thức của `State` có thể capture ngầm `this`; isolate cố gửi toàn bộ object graph của widget, trong đó có các object native không sendable.
- **Fix:** Dùng entry-point top-level `parseEpubRequest`/`exportEpubRequest` với `compute` và request thuần dữ liệu; thêm test parse lẫn export thật qua isolate.
- **Do Not Repeat:** Tác vụ isolate từ widget phải truyền hàm top-level/static và payload thuần dữ liệu. Không đưa closure của `State`, `BuildContext`, controller hay notifier qua isolate.
- **Related Files:** `lib/features/epub_converter/domain/epub_converter.dart`, `lib/features/epub_converter/presentation/epub_converter_screen.dart`, `test/epub_converter_test.dart`

### 2026-07-15 - OpenCC JPShinjitaiCharacters.txt map NGƯỢC chiều tên gọi
- **Symptom:** Bảng simp2jp sinh ra sai — `历` compose ra `歷|曆` (kyūjitai) thay vì `歴|暦` (shinjitai); dict sửa xong vẫn chứa chữ cũ, khó phát hiện vì đa số cặp không qua stage shinjitai vẫn đúng (军→軍 vẫn OK).
- **Root Cause:** File OpenCC `JPShinjitaiCharacters.txt` có format `shinjitai<TAB>kyūjitai` (vd `暦\t曆`) — chiều key→value NGƯỢC với tên file gợi ý. Build script ban đầu đọc xuôi.
- **Fix:** `tool/build_simp2jp.dart` đảo chiều khi parse: `shinjitai[old] = shin` cho từng value; bổ sung cột kyūjitai của bảng jōyō (col2→col1) qua `putIfAbsent`.
- **Do Not Repeat:** Khi dùng bất kỳ dictionary file nào của OpenCC, kiểm chứng chiều mapping bằng vài entry cụ thể (vd 歴/歷, 暦/曆) trước khi compose — đừng tin tên file. Sau khi regenerate assets phải chạy `flutter test test/repair_pipeline_test.dart` (có test 骸骨骑士様… → 騎/異/掛).
- **Related Files:** `tool/build_simp2jp.dart`, `assets/mappings/simp2jp.tsv`

### 2026-07-17 - Riverpod CircularDependencyError khi dictionariesProvider watch translationController
- **Symptom:** Click token để tra nghĩa ném `CircularDependencyError` (bắt bởi gesture handler, debug mode) — app chạy bình thường cho tới khi lookup.
- **Root Cause:** `dictionariesProvider` watch `translationControllerProvider` (để lấy mode), trong khi `TranslationController.translate()` lại `ref.read(dictionariesProvider)` → Riverpod debug assert phát hiện vòng phụ thuộc (kể cả `read` cũng tính).
- **Fix:** Tách mode đang dịch ra `currentModeProvider` (Notifier riêng, chỉ đọc settings). `dictionariesProvider` watch provider này; `setMode` cập nhật cả hai.
- **Do Not Repeat:** Provider A đã bị B `read/watch` thì A không được watch B, kể cả qua `select`. Cần một phần state của B → tách phần đó ra provider riêng.
- **Related Files:** `translation_controller.dart` (currentModeProvider), `dictionaries_provider.dart`

### 2026-07-18 - Android APK build fail: "Could not close incremental caches" (Kotlin/Windows)
- **Symptom:** `flutter build apk` fail exit 1, 3 plugin (flutter_tts, file_selector_android, shared_preferences_android) cùng lỗi `compileDebugKotlin` → `java.lang.Exception: Could not close incremental caches in ...\build\<plugin>\kotlin\compileDebugKotlin\...\class-fq-name-to-source.tab`. Code compile được — lỗi ở bước ĐÓNG incremental cache, không phải lỗi biên dịch.
- **Root Cause:** Bug Kotlin incremental compilation trên Windows (file `.tab` bị khoá / cache hỏng, thường do antivirus quét `build/` giữa chừng). Không phải lỗi code app.
- **Fix:** Thêm `kotlin.incremental=false` vào `android/gradle.properties` (bỏ bước incremental cache) + `flutter clean` để xoá cache hỏng, rồi build lại → OK (app-debug.apk 191MB).
- **Do Not Repeat:** Nếu lỗi tái diễn: đừng sửa code — chạy `flutter clean` rồi build lại; giữ `kotlin.incremental=false`. Cân nhắc loại trừ thư mục `build/` khỏi Windows Defender real-time scan.
- **Related Files:** `android/gradle.properties`

### 2026-07-19 - Chuột phải trong SelectableText trên Windows KHÔNG dời caret khi đã focus
- **Symptom:** Chuột phải vào từ trong ô VietPhrase để paste nghĩa: lần đầu đúng, các lần sau paste sai từ hoặc không làm gì (dùng caret/selection để xác định từ bị nhấn).
- **Root Cause:** Framework Flutter (`text_selection.dart`, `onSecondaryTap`): trên Windows/Linux chỉ gọi `selectPosition` khi field CHƯA có focus; đã focus thì chuột phải giữ nguyên selection cũ rồi `toggleToolbar()`. → selection lúc contextMenuBuilder chạy là vị trí click TRÁI trước đó, không phải chỗ chuột phải.
- **Fix:** `token_text_view.dart`: bọc `Listener.onPointerDown` ghi `event.position` khi `(event.buttons & kSecondaryMouseButton) != 0` vào state (`_secondaryTapPosition`, phải là StatefulWidget vì rebuild xảy ra giữa pointer-down và mở toolbar), rồi trong `contextMenuBuilder` map điểm nhấn → offset bằng `editableTextState.renderEditable.getPositionForPoint(...)`.
- **Do Not Repeat:** Muốn biết "từ nào bị chuột phải" trong SelectableText/TextField: KHÔNG đọc `textEditingValue.selection` — dùng vị trí pointer + `renderEditable.getPositionForPoint`. Lưu ý `&` với `!=` trong Dart: phải viết `(a & b) != 0`.
- **Related Files:** `lib/features/translation/presentation/token_text_view.dart`

### 2026-07-20 - Click giữa 1 cụm đã ghép trong ô Nguồn luôn tra từ đầu cụm, không tra từ ký tự bị click
- **Symptom:** Cụm `少女達` được engine ghép thành 1 token (VD match VietPhrase/Names dài nhất tại vị trí 少). Click vào 女 (giữa cụm) vẫn tra nghĩa của cả `少女達` thay vì tra lại từ 女.
- **Root Cause:** `selectAtSourceOffset` (`token_selection.dart`) chỉ tìm token CHỨA offset rồi luôn dùng `t.sourceStart`/`t.source` (biên đã ghép lúc dịch cả đoạn) — không phân biệt click đúng đầu token hay click giữa token.
- **Fix:** Thêm `TranslationEngine.matchAt(text, offset)` (tái dùng `_longestMatchAt`/`_fallbackToken`) để tra lại đúng 1 match bắt đầu CHÍNH XÁC tại offset. `selectAtSourceOffset`: click đúng đầu token → giữ nguyên (đường nhanh); click giữa token → gọi `matchAt` với `sourceText` gốc để lấy cụm/ký tự đúng vị trí click.
- **Do Not Repeat:** Token list từ `translate()` là kết quả ghép của CẢ đoạn văn — không được coi biên token đó là bất biến khi xử lý tương tác theo TỪNG vị trí click (giống nguyên tắc "đo lại theo pointer thật" ở bug 2026-07-19, không suy diễn từ state đã tính sẵn cho mục đích khác).
- **Related Files:** `lib/features/translation/domain/translation_engine.dart` (`matchAt`), `lib/features/translation/application/token_selection.dart`, `test/engine_test.dart`

### 2026-07-20 - Hover tô đỏ trong ô Nguồn lệch vài ký tự so với vị trí chuột
- **Symptom:** Rê chuột trong ô Nguồn (`source_pane.dart`), cụm được tô đỏ thường không phải cụm dưới con trỏ mà là cụm phía sau vài ký tự.
- **Root Cause:** `_onHover` tự dựng một `TextPainter` riêng (`textDirection: TextDirection.ltr`, `maxWidth` tính tay từ `contentWidth`) rồi trừ tay padding/scroll để suy ra offset — không đảm bảo khớp pixel-cho-pixel với `RenderEditable` thật của `TextField` (theme merge style, cursor width, v.v. có thể khiến metrics lệch), cùng gốc với bug 2026-07-19 bên dưới.
- **Fix:** Bỏ `TextPainter` tự dựng; gắn `GlobalKey` vào `TextField`, duyệt render tree tìm `RenderEditable` thật (`_findRenderEditable`), rồi gọi `renderEditable.getPositionForPoint(event.position)` (toạ độ global từ `MouseRegion.onHover`) để suy offset — chính xác tuyệt đối vì dùng đúng render object đang hiển thị.
- **Do Not Repeat:** KHÔNG tự dựng `TextPainter`/layout riêng để suy vị trí con trỏ trong `TextField`/`SelectableText` đang hiển thị — luôn lấy `RenderEditable` thật (qua `EditableTextState` nếu callback có sẵn, hoặc duyệt render tree qua `GlobalKey` nếu không) và gọi `getPositionForPoint`.
- **Related Files:** `lib/features/translation/presentation/source_pane.dart`

### 2026-07-25 - Cụm từ điển phụ TÁI PHẠM bug "click giữa cụm tra từ đầu cụm" (2026-07-20)
- **Symptom:** `はやめて` — `はや` có trong Nhật Việt (cụm phụ greedy chiếm 0..2), `やめ` có trong Lạc Việt. Click vào `や` vẫn tra `はや`, không tra `やめ`; nếu không có cụm nào bắt đầu tại `や` thì cũng không chọn riêng `や`.
- **Root Cause:** Nhánh cụm từ điển phụ thêm sau bản fix 2026-07-20 lại chặn TRƯỚC vòng token: `selectAtSourceOffset` lấy `_secondaryPhraseAt(offset)` (chỉ cần CHỨA offset) rồi return ngay — lặp đúng lỗi cũ trên `secondaryPhrasesProvider` (danh sách cụm greedy tính sẵn cho cả đoạn).
- **Fix:** `secondary_phrase.dart` tách `_matchAt` khỏi `_matchRun` + hàm public `secondaryPhraseStartingAt(...)` (greedy longest-match bắt đầu ĐÚNG tại offset, giới hạn trong run token unmatched chứa offset). Áp cho CẢ 2 lối vào: `selectAtSourceOffset` (ô Nguồn) và `selectToken` (ô VietPhrase + Hán Việt, cùng đi qua `TokenTextView`) — click đúng đầu cụm → dùng cả cụm; click giữa cụm → `secondaryPhraseStartingAt`; không có → chọn đúng ký tự/token bị click.
- **Do Not Repeat:** Mọi danh sách cụm tính sẵn cho CẢ đoạn (tokens, secondaryPhrases, và các lớp ghép thêm sau này) chỉ được dùng khi click đúng ĐẦU cụm; click giữa cụm phải tra lại tại đúng offset. Thêm lớp ghép mới thì phải áp lại quy tắc này ở CẢ `selectAtSourceOffset` lẫn `selectToken`, đừng chèn nhánh return sớm lên trước.
- **Related Files:** `lib/features/translation/domain/secondary_phrase.dart`, `lib/features/translation/application/token_selection.dart`, `test/secondary_phrase_test.dart`

### 2026-08-18 - Tab "VietPhrase một nghĩa" render cả các tầng nghĩa → click active cụm lệch dần (rõ từ dòng thứ 3)
- **Symptom:** Tab "VietPhrase một nghĩa": click đúng vào một từ thì active nhầm cụm phía sau, phải click lệch về TRƯỚC từ đó một chút mới trúng. Dòng 1–2 gần như không thấy, càng xuống dưới càng lệch nhiều; cuối đoạn click không ăn gì.
- **Root Cause:** Hai lỗi cùng gốc, đều từ 569734f. (1) `_buildTokenSpan` chỉ kiểm tra `paneId == PaneId.vietPhrase`, không biết đang ở tab nào → với mode hiển thị `visualHierarchy`/`tieredNumbered` nó DỰNG LẠI span từ `token.rawValue`, nên tab "một nghĩa" hiện đủ mọi tầng nghĩa thay vì chỉ nghĩa đầu của `displayWithPartOfSpeech`. (2) Bảng `ranges` map caret→cụm lại cộng dồn `text.length` (chuỗi của `widget.textOf`) trong khi span render dài hơn (thêm tầng nghĩa, nhãn `(n) `, `①`, `‖`, `/`) → sai số cộng dồn theo từng cụm, biểu hiện ra là lệch tăng dần theo dòng.
- **Fix:** (1) Thêm cờ `TokenTextView.multiMeaning` (ResultPane truyền `isMultiMeaning`); tab một nghĩa giữ nguyên chuỗi `textOf`, chỉ tô màu nhãn từ loại qua helper `_posLabelSpan` (dùng chung với nhánh 1-nghĩa của tab đa nghĩa). (2) Đo range bằng chính text sẽ render: `tokenSpan.toPlainText(includeSemanticsLabels: false).length` (đúng cách `SelectableText` dựng controller text) thay cho `text.length`, cho cả `ranges` lẫn biến `offset`.
- **Do Not Repeat:** Widget dựng lại nội dung hiển thị từ dữ liệu gốc thay vì dùng chuỗi được truyền vào thì PHẢI biết ngữ cảnh gọi (tab/chế độ), đừng suy từ `paneId`. Và bất cứ khi nào span hiển thị KHÔNG phải chính chuỗi `textOf(token)` (thêm nhãn, ký hiệu, WidgetSpan…), offset dùng để map caret/`getPositionForPoint` phải đo trên text render thật. Cùng họ với các bug "đo lại theo pointer/render object thật" 2026-07-19 và 2026-07-20.
- **Related Files:** `lib/features/translation/presentation/token_text_view.dart`, `lib/features/translation/presentation/result_pane.dart`, `test/token_text_view_caret_test.dart`

### 2026-09-01 - Alias động Sudachi im lặng không sinh gì cho entry dạng thân từ
- **Symptom:** Bật Sudachi variants, mode Nhật, nhưng `吞み込=nuốt chửng` trong SharedVietPhrase không hề bắt `呑み込ま`/`吞みこま`; kết quả dịch y hệt lúc chưa có tính năng, không lỗi, không log.
- **Root Cause:** `SudachiVariantGroups.txt` chỉ chứa thể chia ĐẦY ĐỦ (`吞み込ま`, `吞み込む`), không bao giờ có thân từ `吞み込`. `_aliasesFor` yêu cầu mọi mảnh của key phải là surface nguyên vẹn của một nhóm hoặc kana, gặp `吞` (Hán, không nhóm nào có) là `return` → 0 alias. Test cũ chỉ dùng key dạng đầy đủ nên xanh hết.
- **Fix:** `_normalizeGroups` cắt dần đuôi kana chung của cả nhóm để sinh thêm nhóm thân từ; mảnh không thuộc nhóm nào thì giữ nguyên thay vì bỏ cả key. Kèm hai chốt chặn nhiễu + tốc độ: mảnh phụ chỉ được kana hoá (chặn `切れ`→`斬れ` và `きれ`→`訊れ` — cùng nhóm Sudachi vì chung dạng chuẩn + cách đọc), và segmentation đi greedy longest-match + cache biến thể theo surface (expand 2.034 entry: 56s → 0,12s).
- **Do Not Repeat:** Dữ liệu Sudachi là surface của TỪ, còn entry người dùng thường là thân từ hoặc cụm ghép — test tính năng dựa trên nhóm Sudachi phải có case thân từ (`吞み込`) và case ghép mảnh (`扱い切`), đừng chỉ test dạng từ điển chuẩn. Nhóm Sudachi gộp theo dạng chuẩn + cách đọc nên KHÔNG được coi mọi thành viên là thay thế được cho nhau khi chỉ khớp một mảnh.
- **Related Files:** `lib/features/dictionary/domain/japanese_variant_index.dart`, `lib/features/dictionary/data/dictionary_repository.dart`, `test/japanese_variant_index_test.dart`, `test/dictionary_repository_variant_test.dart`

### 2026-10-06 - Sửa/cập nhật Glossary trong dialog VietPhrase không phản ánh ngay lập tức (hiện target cũ/chờ đọc đĩa)
- **Symptom:** Trong dialog sửa entry VietPhrase/Name (`showSharedEntryEditDialog` / `showUserEntryEditDialog`), khi người dùng bấm "Cập nhật theo VietPhrase" hoặc "Sửa nghĩa Glossary JP/CN", sau khi lưu thành công thì thẻ `_GlossaryStatusCard` đôi khi vẫn giữ nguyên trạng thái hoặc nghĩa cũ, hoặc mất một lúc lâu mới đổi, dù file trên đĩa đã được cập nhật.
- **Root Cause:**
  1. Dialog con (`showGlossaryUpdateDialog`/`showGlossaryEditDialog`) sau khi ghi đĩa chỉ trả về `bool` (hoặc `void`), buộc dialog cha phải gọi `_checkGlossaryIfNeeded` để đọc lại từ đĩa bất đồng bộ.
  2. Race condition: lệnh đọc lại bất đồng bộ không có sequence check (`_glossaryCheckSeq`), nếu có nhiều request đọc/ghi đĩa gối nhau hoặc animation pop của dialog con chạy chậm, kết quả đọc cũ có thể ghi đè kết quả mới.
  3. `GlossaryService` cache payload theo timestamp `mtime`. Trên Windows, filesystem mtime có độ phân giải 1 giây, nếu cập nhật liên tục trong cùng 1 giây thì cache trả lại dữ liệu cũ trừ khi kiểm tra thêm `lengthSync()`.
  4. Đôi khi `showGlossaryUpdateDialog` bị huỷ ghi đĩa nếu kiểm tra `!context.mounted` quá sớm khi Navigator đang pop.
- **Fix:**
  1. `showGlossaryUpdateDialog` và `showGlossaryEditDialog` trả về trực tiếp `Future<GlossaryTerm?>` vừa lưu (kèm `onSaved` báo rõ User hay Global Glossary), không huỷ ghi đĩa khi user đã bấm xác nhận; `notifyGlossaryChanged` bắt `StateError` nếu widget gọi đã unmount.
  2. Dialog cha nhận trực tiếp `GlossaryTerm?` và gọi `_updateGlossaryTermDirectly(term, isUserGlossary: ...)` để cập nhật đồng bộ 0ms lên **cả** `_userGlossaryTerm` / `_globalGlossaryTerm` và `_glossaryTerm` (vì `_GlossaryStatusCard` ưu tiên `userTerm`/`globalTerm` trước `term`), đồng thời gắn `_glossaryCheckSeq` vô hiệu hoá query cũ đến trễ và dùng `forceReload: true` cho cả hai file khi làm mới/tự động cập nhật lúc lưu.
  3. `GlossaryService` & `UserGlossaryService` đọc `forceReload: true` trước mọi thao tác ghi (`upsertAll`/`removeAll`), strip BOM `\uFEFF`, dùng file `.tmp` duy nhất theo `pid` + timestamp và retry `renameWithRetry` khi Windows khoá file tạm thời; `entry_edit_dialog` báo lỗi cụ thể nếu tự động cập nhật thất bại thay vì nuốt lỗi im lặng.
- **Do Not Repeat:** Khi một dialog con thực hiện mutate dữ liệu và dialog cha cần hiển thị ngay kết quả đó, luôn trả về thực thể đã cập nhật (kèm phân loại nguồn nếu card hiển thị tách nhiều field state như `_userGlossaryTerm`/`_globalGlossaryTerm`) để áp dụng đồng bộ 0ms. Mọi thao tác ghi hoặc auto-update đọc file JSON có thể bị tool ngoài sửa (như Glossary) bắt buộc `forceReload: true` trước khi đọc/ghi.
- **Related Files:** `lib/shared/widgets/entry_edit_dialog.dart`, `lib/features/glossary/presentation/glossary_update_dialog.dart`, `lib/features/glossary/data/glossary_service.dart`, `test/entry_edit_dialog_test.dart`

### 2026-10-23 - Hai file từ điển trùng tên ở hai thư mục cha đè chung một cache `.vydc`
- **Symptom:** Khi `DictionaryRepository.loadAll` tải song song 26 file qua `Isolate.run`, các cặp file trùng tên ở hai thư mục khác nhau (`userdata/dictionaries/VietPhrase_japanese.txt` vs `data/jp/generated/VietPhrase_japanese.txt`, hoặc `data/jp/VietPhrase.txt` vs `data/cn/VietPhrase.txt`) dùng chung một đường dẫn `<cacheDir>/<basename>.vydc`, gây race condition ghi đè `.vydc.tmp` trên Windows và có thể phục hồi nhầm dữ liệu khi size/mtime tình cờ khớp.
- **Root Cause:** `AppPaths.cacheFileFor(sourcePath)` chỉ dùng `p.basenameWithoutExtension(sourcePath)` mà bỏ qua thư mục cha của `sourcePath`.
- **Fix:** `AppPaths.cacheFileFor` băm FNV-1a 64-bit đường dẫn thư mục cha đã chuẩn hoá (`p.normalize(p.dirname(sourcePath)).toLowerCase()`) lấy 8 ký tự hex đưa vào tên file cache (`$name.$dirHash$suffix.vydc`).
- **Do Not Repeat:** Mọi khoá cache dẫn xuất từ đường dẫn file phải phân biệt được cả thư mục cha (hoặc đường dẫn tuyệt đối đã chuẩn hoá), không bao giờ chỉ lấy basename khi hệ thống có nhiều tầng thư mục chứa file trùng tên.
- **Related Files:** `lib/core/app_paths.dart`, `test/binary_cache_test.dart`

### 2026-11-30 - Nhấn "Thêm vào Glossary" đôi khi không nhận lần đầu, phải bấm lần 2 (bug #34)
- **Symptom:** Sau khi nhấn "Thêm vào Glossary JP/CN" trong dialog sửa entry VietPhrase, lần đầu tưởng như không có phản hồi — dialog xác nhận không mở. Người dùng bấm lần 2 thì mới hoạt động bình thường.
- **Root Cause:** Hai nguyên nhân phối hợp:
  1. **Filesystem race trong `_refreshGlossaryTermsAfterDirectUpdate`:** Sau khi `_updateGlossaryTermDirectly` đã cập nhật `_glossaryTerm = term` (đúng, đồng bộ 0ms), nó ngay lập tức gọi `_refreshGlossaryTermsAfterDirectUpdate()` để đọc lại đĩa với `forceReload: true`. Nếu đọc đĩa trả về `null` cả hai file (filesystem race giữa ghi và đọc, đặc biệt trên Windows/NTFS), `setState` ghi đè `_glossaryTerm = null` — làm nút "Thêm vào Glossary" tái xuất hiện. Người dùng thấy nút, bấm, nhưng bấm lần đó dialog không làm gì vì `openUpdateDialog` đang chờ `_refreshGlossaryTermsAfterDirectUpdate` hoàn tất.
  2. **Re-entrancy (mất gesture):** Khi `_checkGlossaryIfNeeded` hoàn tất bất đồng bộ và gọi `setState` ngay trong lúc người dùng đang bấm nút, `ValueListenableBuilder` tái build `_GlossaryStatusCard` tạo closure `onAddToGlossary` mới — gesture recognizer cũ bị huỷ, tap đầu bị mất.
- **Fix:**
  1. `_refreshGlossaryTermsAfterDirectUpdate`: nếu đọc đĩa trả `null` cho cả global và user, giữ nguyên `_glossaryTerm` hiện tại thay vì ghi đè bằng null (`refreshed = userTerm ?? globalTerm ?? _glossaryTerm`; `_globalGlossaryTerm = globalTerm ?? _globalGlossaryTerm`; `_userGlossaryTerm = userTerm ?? _userGlossaryTerm`).
  2. `openUpdateDialog`: thêm guard `openingGlossaryDialog` (bool closure) — nếu dialog đang mở thì return ngay, tránh double-open và mất gesture race.
- **Do Not Repeat:** Sau một thao tác ghi đĩa thành công trả về term thực, không bao giờ được overwrite state hợp lệ bằng null từ một lần đọc lại đĩa đến trễ hoặc gặp race. `_refreshGlossaryTermsAfterDirectUpdate` chỉ nên nâng (upsert) state, không hạ (không xoá term đã biết là tồn tại). Các async callback mở dialog phải có guard chống re-entrant.
- **Related Files:** `lib/shared/widgets/entry_edit_dialog.dart`, `test/entry_edit_dialog_test.dart`

