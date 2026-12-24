import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/app/app_navigation_bar.dart';
import 'package:vietnamese_calendar_premium/core/theme/app_theme.dart';

void main() {
  testWidgets('thanh điều hướng có đủ 5 mục và phát lựa chọn tab', (
    tester,
  ) async {
    var selectedIndex = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          bottomNavigationBar: AppNavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (value) => selectedIndex = value,
          ),
        ),
      ),
    );

    expect(find.text('Hôm nay'), findsOneWidget);
    expect(find.text('Lịch'), findsOneWidget);
    expect(find.text('Sự kiện'), findsOneWidget);
    expect(find.text('Văn khấn'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);

    await tester.tap(find.text('Lịch'));
    expect(selectedIndex, 1);
  });
}
