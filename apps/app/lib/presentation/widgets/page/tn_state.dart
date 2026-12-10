import 'package:material_ui/material_ui.dart';
import 'package:team_notes/localization/localization_context.dart';
import 'package:team_notes/presentation/styling/icon_size_styles.dart';
import 'package:team_notes/presentation/styling/loading_size_styles.dart';
import 'package:team_notes/presentation/styling/spacing_styles.dart';
import 'package:team_notes/presentation/styling/text_style_context.dart';
import 'package:team_notes/presentation/styling/tn_theme.dart';
import 'package:team_notes/presentation/widgets/form/tn_button.dart';
import 'package:team_notes/presentation/widgets/loading/tn_loading.dart';

enum _TnStateKind { loading, error, empty }

/// What a page or section shows instead of its content. Every string comes from the caller or from `context.loc`.
class TnState extends StatelessWidget {
  /// A list passes its `TnSkeletonList` as [placeholder].
  const TnState.loading({super.key, this.placeholder, this.loaderSize = LoadingSizeStyles.large})
    : _kind = _TnStateKind.loading,
      title = null,
      body = null,
      icon = null,
      actionLabel = null,
      onAction = null;

  const TnState.error({super.key, required String this.body, required VoidCallback onRetry})
    : _kind = _TnStateKind.error,
      title = null,
      icon = Icons.error_outline,
      actionLabel = null,
      onAction = onRetry,
      placeholder = null,
      loaderSize = LoadingSizeStyles.large;

  const TnState.empty({super.key, required String this.title, this.body, this.icon = Icons.inbox_outlined, this.actionLabel, this.onAction})
    : _kind = _TnStateKind.empty,
      placeholder = null,
      loaderSize = LoadingSizeStyles.large;

  final _TnStateKind _kind;
  final String? title;
  final String? body;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? placeholder;
  final double loaderSize;

  @override
  Widget build(BuildContext context) {
    if (_kind == _TnStateKind.loading) return placeholder ?? Center(child: TnLoading(size: loaderSize));

    final resolvedTitle = _kind == _TnStateKind.error ? context.loc.stateErrorTitle : title;
    final resolvedAction = _kind == _TnStateKind.error ? context.loc.retry : actionLabel;
    final action = onAction;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SpacingStyles.hugeSpacing),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: IconSizeStyles.large, color: _kind == _TnStateKind.error ? context.color.errorInk : context.color.onSurfaceMuted),
            const SizedBox(height: SpacingStyles.mediumSpacing),
            if (resolvedTitle != null) Text(resolvedTitle, textAlign: TextAlign.center, style: context.textStyle.titleMedium),
            if (body != null) ...[
              const SizedBox(height: SpacingStyles.smallSpacing),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: context.textStyle.bodyMedium?.copyWith(color: context.color.onSurfaceMuted),
              ),
            ],
            if (resolvedAction != null && action != null) ...[
              const SizedBox(height: SpacingStyles.largeSpacing),
              TnButton(text: resolvedAction, onPressed: action, type: _kind == _TnStateKind.error ? TnButtonType.outline : TnButtonType.filled),
            ],
          ],
        ),
      ),
    );
  }
}
