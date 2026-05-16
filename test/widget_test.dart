import 'package:flutter_test/flutter_test.dart';

import 'package:remote_class/app.dart';
import 'package:remote_class/features/student/student_client_screen.dart';
import 'package:remote_class/features/teacher/teacher_dashboard_screen.dart';

void main() {
  testWidgets('shows role selection screen', (WidgetTester tester) async {
    await tester.pumpWidget(const RemoteClassApp());

    expect(find.text('RemoteClass'), findsOneWidget);
    expect(find.text('Master Console'), findsOneWidget);
    expect(find.text('Student Service'), findsOneWidget);
  });

  testWidgets('master app opens teacher console directly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const RemoteClassMasterApp());

    expect(find.byType(TeacherDashboardScreen), findsOneWidget);
    expect(find.text('Master Console'), findsNothing);
    expect(find.text('Student Service'), findsNothing);
  });

  testWidgets('student app opens student service directly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const RemoteClassStudentApp());

    expect(find.byType(StudentClientScreen), findsOneWidget);
    expect(find.text('Master Console'), findsNothing);
    expect(find.text('Student Service'), findsNothing);
  });
}
