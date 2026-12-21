import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vietnamese_calendar_premium/app/app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mở ứng dụng và điều hướng 5 mục chính', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'theme_mode': 'light',
      'font_scale': 1.0,
      'weather_enabled': false,
      'notifications_enabled': false,
    });

    await tester.pumpWidget(const ProviderScope(child: LichVietApp()));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Lịch Việt Nam'), findsOneWidget);
    expect(find.text('Lịch'), findsOneWidget);
    expect(find.text('Sự kiện'), findsOneWidget);
    expect(find.text('Văn khấn'), findsOneWidget);
    expect(find.text('Tiện ích'), findsOneWidget);
    expect(find.text('Cài đặt'), findsOneWidget);
  });
}
