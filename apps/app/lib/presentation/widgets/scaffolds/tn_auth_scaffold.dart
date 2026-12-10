import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/widgets/form/tn_card.dart';

/// The scaffold for sign-in and sign-up: one centred card.
class TnAuthScaffold extends StatelessWidget {
  const TnAuthScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SpacingStyles.mediumSpacing),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: SizeStyles.dialogMaxWidth),
              child: TnCard(padding: const EdgeInsets.all(SpacingStyles.largeSpacing), child: child),
            ),
          ),
        ),
      ),
    );
  }
}
