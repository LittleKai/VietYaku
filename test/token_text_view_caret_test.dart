import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietyaku/core/platform_features.dart';
import 'package:vietyaku/features/clipboard/application/clipboard_reader_controller.dart';
import 'package:vietyaku/features/settings/settings_provider.dart';
import 'package:vietyaku/features/translation/application/token_selection.dart';
import 'package:vietyaku/features/translation/application/translation_controller.dart';
import 'package:vietyaku/features/translation/domain/token.dart';
import 'package:vietyaku/features/translation/domain/translation_engine.dart';
import 'package:vietyaku/features/translation/presentation/result_pane.dart';
import 'package:vietyaku/features/translation/presentation/token_text_view.dart';

/// Cụm đầu có 2 tầng nghĩa, cụm sau 1 nghĩa.
const _tokens = [
  Token(
    source: '行',
    sourceStart: 0,
    kind: TokenKind.matched,
    rawValue: 'hành/(2)/đi/bước',
  ),
  Token(source: '。', sourceStart: 1, kind: TokenKind.passthrough),
  Token(
    source: '人',
    sourceStart: 2,
    kind: TokenKind.matched,
    rawValue: 'người',
  ),
];

/// Dữ liệu 3 dòng ngăn bởi '\n': 行。\n人。\n山
const _multiLineTokens = [
  Token(
    source: '行',
    sourceStart: 0,
    kind: TokenKind.matched,
    rawValue: 'hành/(2)/đi',
  ),
  Token(source: '。\n', sourceStart: 1, kind: TokenKind.passthrough),
  Token(
    source: '人',
    sourceStart: 3,
    kind: TokenKind.matched,
    rawValue: 'người',
  ),
  Token(source: '。\n', sourceStart: 4, kind: TokenKind.passthrough),
  Token(
    source: '山',
    sourceStart: 6,
    kind: TokenKind.matched,
    rawValue: 'núi',
  ),
];

class _StubTranslationController extends TranslationController {
  _StubTranslationController(this._initial);
  final TranslationState _initial;

  @override
  TranslationState build() => _initial;
}

class _SpyClipboardController extends ClipboardReaderController {
  final written = <String>[];

  @override
  Future<void> writeClipboard(String text) async {
    written.add(text);
    await super.writeClipboard(text);
  }
}

String _singleMeaningTextOf(Token t) => t.displayWithPartOfSpeech;
String _multiMeaningTextOf(Token t) => t.displayAllWith();

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  List<Token> tokens = _tokens,
  required String Function(Token) textOf,
  required bool multiMeaning,
  TargetPlatform? platform,
  List<Override> extraOverrides = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      ...extraOverrides,
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: platform == null ? null : ThemeData(platform: platform),
        home: Scaffold(
          body: TokenTextView(
            tokens: tokens,
            textOf: textOf,
            paneId: PaneId.vietPhrase,
            multiMeaning: multiMeaning,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<ProviderContainer> _pumpResultPane(
  WidgetTester tester, {
  required List<Token> tokens,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      translationControllerProvider.overrideWith(
        () => _StubTranslationController(
          TranslationState(
            mode: TranslationMode.japanese,
            sourceText: '行。\n人。\n山',
            tokens: tokens,
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: ResultPane())),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

List<String> _mockClipboard(WidgetTester tester) {
  final copied = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<Object?, Object?>;
          copied.add(args['text'] as String? ?? '');
        }
        return null;
      });
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
  return copied;
}

String _renderedText(WidgetTester tester) => tester
    .widget<SelectableText>(find.byType(SelectableText).first)
    .textSpan!
    .toPlainText(includeSemanticsLabels: false);

/// Click vào [target] (offset trong text đang hiển thị) rồi trả cụm được chọn.
Future<TokenSelection?> _tapAtTextOffset(
  WidgetTester tester,
  ProviderContainer container,
  int target,
) async {
  final renderEditable = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  final caretRect = renderEditable.getLocalRectForCaret(
    TextPosition(offset: target),
  );
  await tester.tapAt(
    renderEditable.localToGlobal(caretRect.center + const Offset(2, 0)),
  );
  await tester.pumpAndSettle();
  return container.read(tokenSelectionProvider);
}

void main() {
  testWidgets('tab một nghĩa chỉ hiện nghĩa đầu, không dựng lại từ rawValue', (
    tester,
  ) async {
    await _pump(
      tester,
      textOf: _singleMeaningTextOf,
      multiMeaning: false,
    );
    final rendered = _renderedText(tester);
    expect(rendered, contains('Hành'));
    expect(rendered, isNot(contains('đi')));
    expect(rendered, isNot(contains('bước')));
  });

  testWidgets('tab đa nghĩa vẫn hiện đủ các tầng nghĩa', (tester) async {
    await _pump(tester, textOf: _multiMeaningTextOf, multiMeaning: true);
    final rendered = _renderedText(tester);
    expect(rendered, contains('Hành'));
    expect(rendered, contains('đi'));
    expect(rendered, contains('bước'));
  });

  // Range map caret→cụm phải đo trên text THẬT SỰ render; đo bằng chuỗi của
  // textOf sẽ lệch dần theo từng cụm (click trúng chữ lại active cụm khác).
  for (final (label, textOf, multiMeaning) in [
    ('một nghĩa', _singleMeaningTextOf, false),
    ('đa nghĩa', _multiMeaningTextOf, true),
  ]) {
    testWidgets('tab $label: click đúng chữ nào active cụm đó', (tester) async {
      final container = await _pump(
        tester,
        textOf: textOf,
        multiMeaning: multiMeaning,
      );
      final target = _renderedText(tester).indexOf('gười'); // giữa chữ "Người"
      expect(target, greaterThan(0));

      final selection = await _tapAtTextOffset(tester, container, target);
      expect(selection, isNotNull);
      expect(selection!.start, 2, reason: 'phải chọn cụm 人, không phải cụm 行');
      expect(selection.word, '人');
    });
  }

  group('nhiều dòng và copy toàn bộ', () {
    testWidgets('render nhiều dòng trong đúng 1 SelectableText', (
      tester,
    ) async {
      await _pump(
        tester,
        tokens: _multiLineTokens,
        textOf: _singleMeaningTextOf,
        multiMeaning: false,
      );
      expect(find.byType(SelectableText), findsOneWidget);
      final rendered = _renderedText(tester);
      expect(rendered, 'Hành.\nNgười.\nNúi');
    });

    testWidgets('click caret từng dòng đều chọn đúng token', (tester) async {
      final container = await _pump(
        tester,
        tokens: _multiLineTokens,
        textOf: _singleMeaningTextOf,
        multiMeaning: false,
      );
      final rendered = _renderedText(tester);

      for (final (snippet, expectedStart, expectedWord) in [
        ('ành', 0, '行'),
        ('gười', 3, '人'),
        ('úi', 6, '山'),
      ]) {
        // Chờ quá kDoubleTapTimeout để tap dòng sau không bị hiểu là double-tap.
        await tester.pump(const Duration(milliseconds: 500));
        final target = rendered.indexOf(snippet);
        expect(target, greaterThanOrEqualTo(0));
        final sel = await _tapAtTextOffset(tester, container, target);
        expect(sel, isNotNull);
        expect(sel!.start, expectedStart);
        expect(sel.word, expectedWord);
      }
    });

    testWidgets('selectAll chọn toàn bộ 3 dòng', (tester) async {
      await _pump(
        tester,
        tokens: _multiLineTokens,
        textOf: _singleMeaningTextOf,
        multiMeaning: false,
      );
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      editable.selectAll(SelectionChangedCause.keyboard);
      await tester.pumpAndSettle();

      final value = editable.textEditingValue;
      expect(value.selection.start, 0);
      expect(value.selection.end, value.text.length);
      expect(value.selection.textInside(value.text), 'Hành.\nNgười.\nNúi');
    });

    testWidgets(
      'context menu khi bôi đen không có Sao chép và Chọn tất cả',
      (tester) async {
        PlatformFeatures.debugIsMobileOverride = false;
        addTearDown(() => PlatformFeatures.debugIsMobileOverride = null);
        await _pump(
          tester,
          tokens: _multiLineTokens,
          textOf: _singleMeaningTextOf,
          multiMeaning: false,
          platform: TargetPlatform.windows,
        );
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        // Focus trước để EditableText khởi tạo _selectionOverlay.
        editable.widget.focusNode.requestFocus();
        await tester.pump();
        // Bôi đen một phần qua 2 dòng (dòng 1 -> dòng 2).
        final fullText = editable.textEditingValue.text;
        final partialEnd = fullText.indexOf('.\nNúi');
        editable.userUpdateTextEditingValue(
          editable.textEditingValue.copyWith(
            selection: TextSelection(baseOffset: 0, extentOffset: partialEnd),
          ),
          SelectionChangedCause.drag,
        );
        // Dùng toggleToolbar (giống context menu thật) để khởi tạo overlay.
        editable.toggleToolbar();
        await tester.pumpAndSettle();

        expect(find.text('Thêm vào UserDict'), findsOneWidget);
        expect(find.text('Sao chép'), findsNothing);
        expect(find.text('Chọn tất cả'), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'cảm ứng: context menu khi bôi đen vẫn có Sao chép và Chọn tất cả (ẩn khi đã chọn hết)',
      (tester) async {
        PlatformFeatures.debugIsMobileOverride = true;
        addTearDown(() => PlatformFeatures.debugIsMobileOverride = null);
        final copied = _mockClipboard(tester);
        await _pump(
          tester,
          tokens: _multiLineTokens,
          textOf: _singleMeaningTextOf,
          multiMeaning: false,
          platform: TargetPlatform.android,
        );
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editable.widget.focusNode.requestFocus();
        await tester.pump();
        final fullText = editable.textEditingValue.text;
        final partialEnd = fullText.indexOf('.\nNúi');
        editable.userUpdateTextEditingValue(
          editable.textEditingValue.copyWith(
            selection: TextSelection(baseOffset: 0, extentOffset: partialEnd),
          ),
          SelectionChangedCause.drag,
        );
        editable.toggleToolbar();
        await tester.pumpAndSettle();

        expect(find.text('Chèn vào Bản dịch'), findsOneWidget);
        expect(find.text('Sao chép'), findsOneWidget);
        expect(find.text('Chọn tất cả'), findsOneWidget);

        await tester.tap(find.text('Chọn tất cả'));
        await tester.pumpAndSettle();

        final selAllVal = editable.textEditingValue;
        expect(selAllVal.selection.start, 0);
        expect(selAllVal.selection.end, selAllVal.text.length);
        if (find.text('Sao chép').evaluate().isEmpty) {
          editable.toggleToolbar();
          await tester.pumpAndSettle();
        }
        expect(find.text('Chọn tất cả'), findsNothing);
        expect(find.text('Sao chép'), findsOneWidget);

        await tester.tap(find.text('Sao chép'));
        await tester.pumpAndSettle();
        expect(copied, ['Hành.\nNgười.\nNúi']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'Ctrl+C copy phần bôi đen qua writeAppClipboard để không kích hoạt lại Clipboard Reader',
      (tester) async {
        PlatformFeatures.debugIsMobileOverride = false;
        addTearDown(() => PlatformFeatures.debugIsMobileOverride = null);
        final copied = _mockClipboard(tester);
        final spy = _SpyClipboardController();
        await _pump(
          tester,
          tokens: _multiLineTokens,
          textOf: _singleMeaningTextOf,
          multiMeaning: false,
          platform: TargetPlatform.windows,
          extraOverrides: [
            clipboardReaderControllerProvider.overrideWith(() => spy),
          ],
        );
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editable.widget.focusNode.requestFocus();
        await tester.pump();
        final fullText = editable.textEditingValue.text;
        final partialEnd = fullText.indexOf('.\nNúi');
        editable.userUpdateTextEditingValue(
          editable.textEditingValue.copyWith(
            selection: TextSelection(baseOffset: 0, extentOffset: partialEnd),
          ),
          SelectionChangedCause.drag,
        );
        await tester.pump();

        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();

        expect(spy.written, ['Hành.\nNgười']);
        expect(copied, ['Hành.\nNgười']);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets('nút Copy toàn bộ VietPhrase copy đúng cả 2 tab', (
      tester,
    ) async {
      final copied = _mockClipboard(tester);
      await _pumpResultPane(tester, tokens: _multiLineTokens);

      final copyBtn = find.byTooltip('Copy toàn bộ VietPhrase');
      expect(copyBtn, findsOneWidget);

      // Mặc định tab đa nghĩa (bracketSingleMeaning mặc định true).
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(copied.last, '[Hành/đi].\n[Người].\n[Núi]');

      // Chuyển sang tab một nghĩa.
      await tester.tap(find.text('VietPhrase một nghĩa'));
      await tester.pumpAndSettle();
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(copied.last, 'Hành.\nNgười.\nNúi');
    });

    test('paragraphs giữ đúng partOffset cho \\n, \\r\\n và selectionSourceKey nhiều dòng', () {
      const tokens = [
        Token(
          source: '行',
          sourceStart: 0,
          kind: TokenKind.matched,
          rawValue: 'hành',
        ),
        Token(source: '。\r\nA\nB', sourceStart: 1, kind: TokenKind.passthrough),
        Token(
          source: '人',
          sourceStart: 7,
          kind: TokenKind.matched,
          rawValue: 'người',
        ),
      ];
      final paras = TokenTextView.paragraphs(tokens);
      expect(paras.length, 3);
      expect(paras[0].map((t) => (t.source, t.sourceStart)).toList(), [
        ('行', 0),
        ('。', 1),
      ]);
      // '。\r\n' dài 3 => 'A' bắt đầu tại 4; 'A\n' dài 2 => 'B' bắt đầu tại 6.
      expect(paras[1].map((t) => (t.source, t.sourceStart)).toList(), [
        ('A', 4),
      ]);
      expect(paras[2].map((t) => (t.source, t.sourceStart)).toList(), [
        ('B', 6),
        ('人', 7),
      ]);
      final all = paras.expand((p) => p).toList();
      expect(selectionSourceKey(all, [all.first, all.last]), '行AB人');
    });

    testWidgets(
      'onSelectionChanged bỏ qua SelectionChangedCause.drag kể cả khi collapsed',
      (tester) async {
        final container = await _pump(
          tester,
          tokens: _multiLineTokens,
          textOf: _singleMeaningTextOf,
          multiMeaning: false,
        );
        final selectable = tester.widget<SelectableText>(
          find.byType(SelectableText),
        );
        selectable.onSelectionChanged?.call(
          const TextSelection.collapsed(offset: 1),
          SelectionChangedCause.drag,
        );
        await tester.pump();
        expect(container.read(tokenSelectionProvider), isNull);

        selectable.onSelectionChanged?.call(
          const TextSelection.collapsed(offset: 1),
          SelectionChangedCause.tap,
        );
        await tester.pump();
        expect(container.read(tokenSelectionProvider)?.word, '行');
      },
    );

    testWidgets('đổi selection chỉ đổi span đang chọn, giữ nguyên plain text', (
      tester,
    ) async {
      final container = await _pump(
        tester,
        tokens: _multiLineTokens,
        textOf: _singleMeaningTextOf,
        multiMeaning: false,
      );
      List<InlineSpan> currentSpans() => tester
          .widget<SelectableText>(find.byType(SelectableText))
          .textSpan!
          .children!;

      final beforeSpans = currentSpans();
      container
          .read(tokenSelectionProvider.notifier)
          .selectToken(_multiLineTokens[0]);
      await tester.pump();
      expect(_renderedText(tester), 'Hành.\nNgười.\nNúi');
      final firstSelected = currentSpans();
      expect(firstSelected[0].style?.fontWeight, FontWeight.bold);
      expect(identical(firstSelected.last, beforeSpans.last), isTrue);

      container
          .read(tokenSelectionProvider.notifier)
          .selectToken(_multiLineTokens[2]);
      await tester.pump();
      expect(_renderedText(tester), 'Hành.\nNgười.\nNúi');
      final secondSelected = currentSpans();
      expect(secondSelected[0].style?.fontWeight, isNot(FontWeight.bold));
      expect(identical(secondSelected[0], beforeSpans[0]), isTrue);
      // 'Hành', '.', '\n', 'Người' -> index 3 là token '人'.
      expect(secondSelected[3].style?.fontWeight, FontWeight.bold);
    });
  });
}
