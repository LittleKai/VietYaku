import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:window_manager/window_manager.dart';

import 'core/platform_features.dart';
import 'core/theme/app_theme.dart';
import 'core/window_maximize.dart';
import 'features/clipboard/application/clipboard_reader_controller.dart';
import 'features/dictionary/application/dictionaries_provider.dart';
import 'features/dictionary_search/presentation/dictionary_search_screen.dart';
import 'features/dictionary_sync/application/dictionary_sync_controller.dart';
import 'features/dictionary_sync/presentation/sync_reminder_dialog.dart';
import 'features/epub_converter/presentation/epub_converter_screen.dart';
import 'features/glossary/application/glossary_service_provider.dart';
import 'features/glossary/application/glossary_sync_controller.dart';
import 'features/glossary/data/glossary_service.dart';
import 'features/glossary/data/user_glossary_service.dart';
import 'features/glossary/presentation/glossary_sync_screen.dart';
import 'features/project/presentation/project_screen.dart';
import 'features/settings/appearance_screen.dart';
import 'features/settings/settings_provider.dart';
import 'features/settings/settings_screen.dart';
import 'features/translation/application/translation_controller.dart';
import 'features/translation/domain/translation_engine.dart';
import 'features/translation/presentation/translate_screen.dart';
import 'features/update/application/update_controller.dart';
import 'features/update/presentation/update_dialog.dart';

class VietYakuApp extends ConsumerWidget {
  const VietYakuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fontFamily = ref.watch(
      settingsProvider.select((s) => s.uiFontFamily),
    );
    final fontScale = ref.watch(settingsProvider.select((s) => s.uiFontScale));
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp(
      // Không kèm số phiên bản: chuỗi này hiện ở màn đa nhiệm Android và sẽ
      // sai ngay khi app lên bản mới (thanh tiêu đề Windows do window_manager
      // đặt lại theo PackageInfo trong initState).
      title: 'VietYaku',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fontFamily: fontFamily, fontScale: fontScale),
      darkTheme: AppTheme.dark(fontFamily: fontFamily, fontScale: fontScale),
      themeMode: themeMode,
      // Tắt cây semantics app-wide: né bug engine Flutter Windows
      // (accessibility_bridge.cc "Failed to update ui::AXTree" → app crash khi
      // Windows AT poll semantics). Đánh đổi: không hỗ trợ screen-reader —
      // chấp nhận được cho công cụ desktop cá nhân. Chọn/copy text vẫn chạy.
      builder: (context, child) =>
          ExcludeSemantics(child: child ?? const SizedBox.shrink()),
      home: const HomeShell(),
    );
  }
}

/// Ứng dụng độc lập cho cửa sổ Windows tách rời "Đồng bộ Glossary ↔ VietPhrase".
class GlossarySyncWindowApp extends ConsumerStatefulWidget {
  const GlossarySyncWindowApp({
    super.key,
    this.initialMode = TranslationMode.japanese,
  });

  final TranslationMode initialMode;

  @override
  ConsumerState<GlossarySyncWindowApp> createState() =>
      _GlossarySyncWindowAppState();
}

class _GlossarySyncWindowAppState extends ConsumerState<GlossarySyncWindowApp> {
  @override
  void initState() {
    super.initState();
    final bridge = ref.read(windowsClipboardBridgeProvider);
    bridge.onWindowSyncEvent = _handleSyncWindowEvent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentMode = ref.read(translationControllerProvider).mode;
      if (currentMode != widget.initialMode) {
        ref
            .read(translationControllerProvider.notifier)
            .setMode(widget.initialMode);
      }
    });
  }

  Future<void> _handleSyncWindowEvent(
    String method,
    Map<String, Object?> payload,
  ) async {
    if (!mounted) return;
    if (method == 'syncWindowActivated') {
      final modeName = payload['mode'];
      if (modeName is String) {
        final targetMode = modeName == TranslationMode.chinese.name
            ? TranslationMode.chinese
            : TranslationMode.japanese;
        if (ref.read(translationControllerProvider).mode != targetMode) {
          ref.read(translationControllerProvider.notifier).setMode(targetMode);
        }
      }
    }
    try {
      await ref.read(sharedPreferencesProvider).reload();
      if (!mounted) return;
      ref.invalidate(settingsProvider);
    } catch (_) {}
    GlossaryService.clearCache();
    UserGlossaryService.clearCache();
    ref.read(glossaryEntryRevisionProvider.notifier).state++;
    final type = payload['type'];
    final vietPhraseChanged =
        type == 'vietPhraseChanged' || payload['vietPhraseChanged'] == true;
    if (vietPhraseChanged) {
      invalidateVietPhraseSyncIndex();
      await ref.read(dictionariesProvider.notifier).reload();
      if (!mounted) return;
    }
    ref.invalidate(
      glossarySyncRowsProvider(GlossarySyncDirection.glossaryToVietPhrase),
    );
    ref.invalidate(
      glossarySyncRowsProvider(GlossarySyncDirection.vietPhraseToGlossary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fontFamily = ref.watch(
      settingsProvider.select((s) => s.uiFontFamily),
    );
    final fontScale = ref.watch(settingsProvider.select((s) => s.uiFontScale));
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp(
      title: 'Đồng bộ Glossary ↔ VietPhrase — VietYaku',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fontFamily: fontFamily, fontScale: fontScale),
      darkTheme: AppTheme.dark(fontFamily: fontFamily, fontScale: fontScale),
      themeMode: themeMode,
      builder: (context, child) =>
          ExcludeSemantics(child: child ?? const SizedBox.shrink()),
      home: const GlossarySyncScreen(isStandaloneWindow: true),
    );
  }
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _selectedIndex = 0;
  bool _isExtended = false;

  @override
  void initState() {
    super.initState();
    ref.read(windowsClipboardBridgeProvider).onWindowSyncEvent =
        _handleMainWindowSyncEvent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        ensureWindowMaximized();
        PackageInfo.fromPlatform()
            .then((info) {
              windowManager.setTitle('VietYaku v${info.version}');
            })
            .catchError((_) {});
      }
      final settings = ref.read(settingsProvider);
      if (settings.autoCheckUpdates) {
        ref
            .read(updateControllerProvider.notifier)
            .checkForUpdate(silent: true);
      }
      if (settings.autoSyncDictionary) {
        // Kéo tuần tự cả hai ngôn ngữ (sync() chặn chạy song song).
        () async {
          final notifier = ref.read(dictionarySyncProvider.notifier);
          for (final mode in TranslationMode.values) {
            try {
              await notifier.sync(mode);
            } catch (_) {
              // Lỗi mạng đã vào state.message; bỏ qua, kéo ngôn ngữ tiếp theo.
            }
          }
        }();
      } else {
        // Tự động đồng bộ đã kéo bản mới mỗi lần mở app nên không cần nhắc.
        maybeShowSyncReminderDialog(context, ref);
      }
    });
  }

  void _handleMainWindowSyncEvent(
    String method,
    Map<String, Object?> payload,
  ) {
    if (!mounted || method != 'glossaryWindowChanged') return;
    GlossaryService.clearCache();
    UserGlossaryService.clearCache();
    ref.read(glossaryEntryRevisionProvider.notifier).state++;
    final vietPhraseChanged = payload['vietPhraseChanged'] == true;
    if (vietPhraseChanged) {
      invalidateVietPhraseSyncIndex();
      unawaited(
        ref.read(dictionarySyncProvider.notifier).reloadCurrentTranslation(),
      );
    }
    ref.invalidate(
      glossarySyncRowsProvider(GlossarySyncDirection.glossaryToVietPhrase),
    );
    ref.invalidate(
      glossarySyncRowsProvider(GlossarySyncDirection.vietPhraseToGlossary),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Khởi tạo bridge Windows ngay khi app chạy; setting quyết định có đăng ký
    // WM_CLIPBOARDUPDATE + Ctrl+Shift+V hay không.
    ref.watch(clipboardReaderControllerProvider);
    ref.listen(settingsProvider, (previous, next) {
      if (previous != null && previous != next) {
        unawaited(
          ref.read(windowsClipboardBridgeProvider).notifyGlossaryWindow({
            'type': 'settingsChanged',
          }),
        );
      }
    });
    ref.listen(updateControllerProvider.select((s) => s.phase), (
      previous,
      next,
    ) {
      if (next == UpdatePhase.available) {
        maybeShowUpdateDialog(context, ref);
      }
    });

    final destinations = homeDestinations();
    // Danh sách chỉ đổi theo nền tảng (không đổi lúc chạy), nhưng vẫn kẹp lại
    // để không bao giờ trỏ ra ngoài mảng.
    final selectedIndex = _selectedIndex.clamp(0, destinations.length - 1);
    final body = IndexedStack(
      index: selectedIndex,
      children: [for (final d in destinations) d.screen],
    );

    return PopScope(
      // Android: nút Back ở tab phụ quay về tab Dịch thay vì thoát app.
      canPop: selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selectedIndex = 0);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < compactWidthBreakpoint) {
            return Scaffold(
              body: SafeArea(bottom: false, child: body),
              bottomNavigationBar: NavigationBar(
                selectedIndex: selectedIndex,
                onDestinationSelected: (index) =>
                    setState(() => _selectedIndex = index),
                destinations: [
                  for (final d in destinations)
                    NavigationDestination(
                      icon: _NavIcon(icon: d.icon, color: d.color),
                      selectedIcon: _NavIcon(
                        icon: d.selectedIcon,
                        color: d.color,
                        selected: true,
                      ),
                      label: d.label,
                    ),
                ],
              ),
            );
          }

          final canExtend = constraints.maxWidth >= 920;
          final extended = canExtend && _isExtended;
          final disableAnimations = MediaQuery.disableAnimationsOf(context);

          return Scaffold(
            body: Stack(
              children: [
                Row(
                  children: [
                    AnimatedContainer(
                      duration: disableAnimations
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerLowest,
                      child: NavigationRail(
                        extended: extended,
                        minWidth: 76,
                        minExtendedWidth: 224,
                        groupAlignment: -1,
                        selectedIndex: selectedIndex,
                        onDestinationSelected: (index) =>
                            setState(() => _selectedIndex = index),
                        labelType: extended
                            ? null
                            : NavigationRailLabelType.none,
                        leading: _SidebarHeader(extended: extended),
                        destinations: [
                          for (final d in destinations)
                            NavigationRailDestination(
                              icon: _NavIcon(icon: d.icon, color: d.color),
                              selectedIcon: _NavIcon(
                                icon: d.selectedIcon,
                                color: d.color,
                                selected: true,
                              ),
                              label: Text(d.label),
                              padding: const EdgeInsets.symmetric(vertical: 4),
                            ),
                        ],
                      ),
                    ),
                    const VerticalDivider(thickness: 1, width: 1),
                    Expanded(child: body),
                  ],
                ),
                if (canExtend)
                  AnimatedPositioned(
                    duration: disableAnimations
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    left: (extended ? 224 : 76) - 12,
                    top: 56,
                    child: _SidebarToggleButton(
                      extended: extended,
                      onPressed: () =>
                          setState(() => _isExtended = !_isExtended),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Một mục điều hướng chính. Dùng chung cho NavigationRail (rộng) và
/// NavigationBar (hẹp) để hai bố cục không lệch nhau.
class HomeDestination {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Color color;
  final Widget screen;

  const HomeDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.color,
    required this.screen,
  });
}

/// Các tab chính, đã lọc theo nền tảng (EPUB chỉ có trên desktop).
List<HomeDestination> homeDestinations() => [
  const HomeDestination(
    label: 'Dịch',
    icon: Icons.translate_outlined,
    selectedIcon: Icons.translate,
    color: Color(0xFF1565C0),
    screen: TranslateScreen(),
  ),
  if (PlatformFeatures.projectEditor)
    const HomeDestination(
      label: 'Project',
      icon: Icons.segment_outlined,
      selectedIcon: Icons.segment,
      color: Color(0xFF00897B),
      screen: ProjectScreen(),
    ),
  const HomeDestination(
    label: 'Tìm kiếm',
    icon: Icons.manage_search_outlined,
    selectedIcon: Icons.manage_search,
    color: Color(0xFF5E35B1),
    screen: DictionarySearchScreen(),
  ),
  const HomeDestination(
    label: 'Giao diện',
    icon: Icons.palette_outlined,
    selectedIcon: Icons.palette,
    color: Color(0xFF7B1FA2),
    screen: AppearanceScreen(),
  ),
  const HomeDestination(
    label: 'Cài đặt',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings,
    color: Color(0xFFEF6C00),
    screen: SettingsScreen(),
  ),
  if (PlatformFeatures.epubConverter)
    const HomeDestination(
      label: 'EPUB',
      icon: Icons.auto_stories_outlined,
      selectedIcon: Icons.auto_stories,
      color: Color(0xFF00897B),
      screen: EpubConverterScreen(),
    ),
];

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.icon,
    required this.color,
    this.selected = false,
  });

  final IconData icon;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final resolved = Theme.of(context).brightness == Brightness.dark
        ? Color.lerp(color, Colors.white, 0.32)!
        : color;
    return Icon(
      icon,
      color: resolved.withValues(alpha: selected ? 1 : 0.82),
      size: selected ? 25 : 24,
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final brand = Image.asset(
      'assets/branding/app_icon.png',
      width: 36,
      height: 36,
      filterQuality: FilterQuality.high,
    );

    if (!extended) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
        child: brand,
      );
    }

    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        final version = snapshot.data?.version ?? '';
        return SizedBox(
          width: 224,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              children: [
                brand,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'VietYaku',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (version.isNotEmpty)
                        Text(
                          'v$version',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SidebarToggleButton extends StatefulWidget {
  const _SidebarToggleButton({required this.extended, required this.onPressed});

  final bool extended;
  final VoidCallback onPressed;

  @override
  State<_SidebarToggleButton> createState() => _SidebarToggleButtonState();
}

class _SidebarToggleButtonState extends State<_SidebarToggleButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _isHovered
                ? colorScheme.primaryContainer
                : colorScheme.surface,
            border: Border.all(
              color: _isHovered
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isHovered ? 0.12 : 0.06),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            widget.extended ? Icons.chevron_left : Icons.chevron_right,
            size: 16,
            color: _isHovered
                ? colorScheme.onPrimaryContainer
                : colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
