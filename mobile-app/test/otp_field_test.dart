import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/features/auth/presentation/widgets/auth_widgets.dart';

void main() {
  testWidgets('OTP boxes show typed digits and fire onCompleted at 6', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final formKey = GlobalKey<FormState>();
    var completed = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Form(
          key: formKey,
          child: OtpField(controller: controller, onCompleted: () => completed++),
        ),
      ),
    ));

    // Empty code fails validation and shows the error under the boxes.
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();

    await tester.enterText(find.byType(TextField), '12a3');
    await tester.pump();
    expect(controller.text, '123');
    for (final d in ['1', '2', '3']) {
      expect(find.text(d), findsOneWidget);
    }
    expect(completed, 0);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    expect(completed, 1);
    expect(formKey.currentState!.validate(), isTrue);
    expect(tester.takeException(), isNull);
  });
}
