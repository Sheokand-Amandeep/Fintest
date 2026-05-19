import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fintracker/section_auth/auth_controller.dart';
import 'package:fintracker/section_profile/app_notes_screen.dart';
import 'package:fintracker/section_profile/user_profile_screen.dart';

void main() {
  group('Profile & Auth Screens Test', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets('AppNotesScreen renders ValueNotifier correctly without _isLoading', (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: AppNotesScreen(),
      ));

      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('App Notes'), findsOneWidget);
    });

    testWidgets('UserProfileScreen renders UI correctly with extensions and optimized regex', (WidgetTester tester) async {
      final authController = AuthController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: UserProfileScreen(
            authController: authController,
          ),
        ),
      ));

      await tester.pumpAndSettle();

      expect(find.text('User Profile'), findsOneWidget);
      expect(find.text('Switch Role'), findsOneWidget);
      
      expect(find.text('Current Session'), findsOneWidget);
      expect(find.text('Admin'), findsWidgets);
      expect(find.text('Power User'), findsWidgets);
      
      // Ensure the permissions matrix is visible or scrollable.
      // But only visible if admin/powerUser! Let's switch to Admin.
      await tester.tap(find.text('Admin').last);
      await tester.pumpAndSettle();

      final table = find.byType(DataTable);
      expect(table, findsOneWidget);
      
      // Verify the formatted text output from the regex cache
      expect(find.text('Page Home Balance'), findsOneWidget);
      expect(find.text('Get Transaction Active Months'), findsOneWidget);
    });
  });
}
