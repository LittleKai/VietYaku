import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietyaku/app.dart';
import 'package:vietyaku/features/settings/settings_provider.dart';

void main() {
  testWidgets('HomeShell shows translation, search, appearance, settings and EPUB', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const VietYakuApp(),
      ),
    );
    await tester.pump();

    // "Sửa từ điển" nằm trong tab Cài đặt; tab "Project" đang tạm ẩn.
    expect(find.text('Dịch'), findsWidgets);
    expect(find.text('Project'), findsNothing);
    expect(find.text('Tìm kiếm'), findsOneWidget);
    expect(find.text('EPUB'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    final labels = rail.destinations
        .map((destination) => (destination.label as Text).data)
        .toList();
    expect(labels, [
      'Dịch',
      'Tìm kiếm',
      'Giao diện',
      'Cài đặt',
      'EPUB',
    ]);
  });
}
