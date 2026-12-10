import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/form/tn_text_field.dart';
import 'package:team_notes/presentation/widgets/loading/tn_loading.dart';
import 'package:team_notes/presentation/widgets/loading/tn_skeleton.dart';
import 'package:team_notes/presentation/widgets/page/tn_state.dart';

import '../../helpers/test_app.dart';

void main() {
  group('TnButton', () {
    testWidgets('a loading button shows a spinner, keeps its label for screen readers and ignores taps', (tester) async {
      var taps = 0;
      await pumpTestApp(
        tester: tester,
        child: TnButton(text: 'Save', isLoading: true, onPressed: () => taps++),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel('Save'), findsOneWidget);
      await tester.tap(find.byType(TnButton));
      expect(taps, 0);
    });

    testWidgets('every type taps when enabled and none when disabled', (tester) async {
      for (final type in TnButtonType.values) {
        var taps = 0;
        await pumpTestApp(
          tester: tester,
          child: TnButton(text: type.name, type: type, leadingIcon: Icons.add, onPressed: () => taps++),
        );
        await tester.tap(find.text(type.name));
        expect(taps, 1, reason: type.name);

        await pumpTestApp(
          tester: tester,
          child: TnButton(text: type.name, type: type, isEnabled: false, onPressed: () => taps++),
        );
        await tester.tap(find.text(type.name));
        expect(taps, 1, reason: type.name);
      }
    });
  });

  group('TnTextField', () {
    testWidgets('stops input at maxLength and leaves an optional field valid when empty', (tester) async {
      final key = GlobalKey<FormState>();
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pumpTestApp(
        tester: tester,
        child: Scaffold(
          body: Form(
            key: key,
            child: Column(
              children: [
                TnTextField(label: 'Title', controller: controller, maxLength: 5),
                const TnTextField(label: 'Body', isRequired: false),
              ],
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, 'abcdefgh');
      expect(controller.text, 'abcde');
      expect(key.currentState!.validate(), isTrue);
    });

    testWidgets('a read-only field shows the lock and cannot be edited', (tester) async {
      await pumpTestApp(
        tester: tester,
        child: const Scaffold(body: TnTextField(label: 'Title', readOnly: true)),
      );
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(tester.widget<EditableText>(find.byType(EditableText)).readOnly, isTrue);
    });
  });

  group('TnState and loaders', () {
    testWidgets('error shows the localized title and calls retry', (tester) async {
      var retries = 0;
      final loc = await pumpTestApp(
        tester: tester,
        locale: nl,
        child: Scaffold(
          body: TnState.error(body: 'body', onRetry: () => retries++),
        ),
      );
      expect(find.text(loc.stateErrorTitle), findsOneWidget);
      await tester.tap(find.text(loc.retry));
      expect(retries, 1);
    });

    testWidgets('loading uses the given placeholder or the loader', (tester) async {
      await pumpTestApp(
        tester: tester,
        child: const Scaffold(body: TnState.loading()),
      );
      expect(find.byType(TnLoading), findsOneWidget);

      await pumpTestApp(
        tester: tester,
        child: const Scaffold(body: TnState.loading(placeholder: TnSkeletonList(itemCount: 2))),
      );
      expect(find.byType(TnSkeleton), findsNWidgets(2));
    });

    testWidgets('the skeleton settles when the OS asks for reduced motion', (tester) async {
      await pumpTestApp(
        tester: tester,
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: TnSkeleton()),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
