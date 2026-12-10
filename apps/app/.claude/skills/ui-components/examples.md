# UI component examples

Usage shapes for the project widgets. `App*` stands for `Tn*`. Check the widget file
for the exact parameters before copying.

## Buttons

```dart
// Primary
AppButton(text: context.loc.save, onPressed: _submit)

// Secondary
AppButton(
  text: context.loc.cancel,
  type: AppButtonType.outline,
  onPressed: () => Navigator.of(context).pop(),
)

// Destructive
AppButton(
  text: context.loc.delete,
  color: context.color.error,
  leadingIcon: const Icon(Icons.delete_outline),
  onPressed: _confirmDelete,
)

// Link style
AppButton(
  text: context.loc.forgotPassword,
  type: AppButtonType.text,
  onPressed: () => context.pushNamed(RouteNames.forgotPassword),
)

// Loading: the button shows its own spinner and blocks the tap
AppButton(text: context.loc.signIn, isLoading: isSubmitting, onPressed: _submit)

// Unavailable for another reason
AppButton(text: context.loc.submit, isEnabled: formIsValid, onPressed: _submit)

// Icon-only
AppIconButton(icon: Icons.close, tooltip: context.loc.close, onPressed: _close)
```

## Text fields

```dart
// Required email
AppTextField(
  label: context.loc.emailLabel,
  controller: emailController,
  isEmail: true,
  keyboardType: TextInputType.emailAddress,
)

// Optional phone
AppTextField(
  label: context.loc.phoneLabel,
  controller: phoneController,
  isPhoneNumber: true,
  isRequired: false,
)

// Multi-line notes
AppTextField(
  label: context.loc.notesLabel,
  controller: notesController,
  isRequired: false,
  maxLines: 5,
)

// Value-dependent validation (preferred)
AppTextField(
  label: context.loc.amountLabel,
  controller: amountController,
  isNumberOnly: true,
  validator: (value) =>
      (int.tryParse(value ?? '') ?? 0) <= 0 ? context.loc.amountMustBePositive : null,
)

// Server-side conflict (legacy flag pair; reset on edit)
AppTextField(
  label: context.loc.usernameLabel,
  controller: usernameController,
  isUsername: true,
  customValidatorLogic: usernameTaken,
  customValidatorText: context.loc.usernameTakenError,
  onChanged: (_) => setUsernameTaken(false),
)

// Password with strength indicator
Column(children: [
  AppPasswordTextField(controller: passwordController, label: context.loc.passwordLabel),
  const SizedBox(height: SpacingStyles.smallSpacing),
  AppPasswordStrengthIndicator(password: passwordController.text),
])
```

## Dropdown

```dart
AppDropdown<ItemStatus>(
  label: context.loc.statusLabel,
  hint: context.loc.statusHint,
  value: selected,
  items: ItemStatus.values
      .map((s) => DropdownMenuItem(value: s, child: Text(s.label(context.loc))))
      .toList(),
  onChanged: isSaving ? null : controller.setStatus,
  fullWidth: true,
)
```

## Confirm dialog

```dart
final confirmed = await showAppDialog<bool>(
  context: context,
  builder: (dialogContext) => AppDialog(
    maxWidth: 480,
    child: Padding(
      padding: const EdgeInsets.all(SpacingStyles.largeSpacing),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(label: dialogContext.loc.confirmDeleteTitle),
          const SizedBox(height: SpacingStyles.smallSpacing),
          Text(dialogContext.loc.confirmDeleteBody),
          const SizedBox(height: SpacingStyles.largeSpacing),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: SpacingStyles.smallSpacing,
            runSpacing: SpacingStyles.smallSpacing,
            children: [
              AppButton(
                text: dialogContext.loc.cancel,
                type: AppButtonType.text,
                onPressed: () => Navigator.pop(dialogContext, false),
              ),
              AppButton(
                text: dialogContext.loc.delete,
                color: dialogContext.color.error,
                onPressed: () => Navigator.pop(dialogContext, true),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
);
if (confirmed == true) await _performDelete();
```

## Async action inside a dialog

```dart
Future<void> _activate(BuildContext context) async {
  final navigatorContext = Navigator.of(context).context; // outlives the dialog
  try {
    await controller.activate(itemId: item.id);
  } catch (error) {
    final target = context.mounted ? context : navigatorContext;
    if (!target.mounted) return;
    AppSnackBar.showError(context: target, exception: error);
  }
}
```

## Cards

```dart
// Summary block: the card owns the padding
AppCard(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.loc.totalItems, style: context.textStyle.labelMedium),
      const SizedBox(height: SpacingStyles.extraSmallSpacing),
      Text('$count', style: context.textStyle.headlineLarge),
    ],
  ),
)

// Full-bleed list inside a card
AppCard(
  padding: EdgeInsets.zero,
  child: ListView.separated(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    itemCount: items.length,
    separatorBuilder: (_, __) => const Divider(height: 1),
    itemBuilder: (_, i) => _ItemTile(item: items[i]),
  ),
)
```

## Chips

```dart
// Single-select filter row
Wrap(
  spacing: SpacingStyles.smallSpacing,
  runSpacing: SpacingStyles.smallSpacing,
  children: [
    for (final status in ItemStatus.values)
      AppChip(
        label: status.label(context.loc),
        isSelected: filter == status,
        type: AppChipType.elevated,
        onSelected: (selected) {
          if (selected) controller.setStatusFilter(status);
        },
      ),
  ],
)

// Removable tag
AppChip(
  label: tag.name,
  isSelected: true,
  onSelected: (_) {},
  onDeleted: () => controller.removeTag(tag.id),
  deleteTooltip: context.loc.removeTag,
)
```

## Switch and picture choices

```dart
AppSwitch(
  label: context.loc.includeArchived,
  description: context.loc.includeArchivedHint,
  value: includeArchived,
  onChanged: isSaving ? null : (value) => setIncludeArchived(value),
)

Wrap(
  spacing: SpacingStyles.smallSpacing,
  runSpacing: SpacingStyles.smallSpacing,
  children: [
    for (final option in options)
      AppSelectableTile(
        label: context.loc.colorOption(option.name),
        isSelected: option.id == chosenId,
        onTap: isSaving ? null : () => choose(option.id),
        child: _Swatch(color: option.color),
      ),
  ],
)
```

## Section headers

```dart
AppSectionHeader(label: context.loc.profileSection)
AppSectionHeader(label: context.loc.addressSection, variant: AppSectionHeaderVariant.secondary)
AppSectionHeader(label: context.loc.otherGroup, variant: AppSectionHeaderVariant.muted)
AppSubHeader(label: context.loc.notesLabel)
```

## Error and empty states

```dart
itemsAsync.when(
  loading: () => const AppSkeletonList(),
  error: (error, _) => AppErrorState(
    message: context.loc.itemsLoadError,
    onRetry: () => ref.invalidate(itemsProvider),
  ),
  data: (items) => items.isEmpty
      ? AppEmptyState(
          message: context.loc.itemsEmpty,
          actionLabel: context.loc.addItem,
          onAction: () => context.pushNamed(RouteNames.addItem),
        )
      : _ItemList(items: items),
)
```
