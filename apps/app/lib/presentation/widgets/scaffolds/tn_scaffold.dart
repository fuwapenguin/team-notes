import 'package:material_ui/material_ui.dart';
import 'package:team_notes/presentation/styling/size_styles.dart';

/// The app's scaffold: an optional app bar and a body that stops growing on a wide screen.
class TnScaffold extends StatelessWidget {
  const TnScaffold({super.key, this.title, required this.body, this.leading, this.actions = const [], this.floatingActionButton});

  /// No app bar when null, as on the splash.
  final String? title;
  final Widget body;

  /// For a top-level route, which has no implied back button when nothing lies underneath.
  final Widget? leading;
  final List<Widget> actions;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: title == null ? null : AppBar(leading: leading, title: Text(title!), actions: actions),
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SizeStyles.contentMaxWidth),
            child: body,
          ),
        ),
      ),
    );
  }
}
