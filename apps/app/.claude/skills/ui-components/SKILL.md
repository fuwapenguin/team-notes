---
name: ui-components
description: Rules for Team Notes's own widget library (buttons, text fields, dialogs, cards, chips, switches, section headers, scaffolds, snack bars, loading/empty/error states) — use the project widget instead of raw Material, the API conventions each wrapper follows, dialog layout and async gotchas, accessibility, and when to create a new wrapper. Use whenever building or reviewing a screen, form, button, dialog or any UI element.
---

# UI components

Team Notes has its own widget library under `lib/presentation/widgets/`, grouped by kind
(`form/`, `dialog/`, `feedback/`, `loading/`, `media/`, `scaffolds/`, `menus/`, …), one widget per
file. Names below use the `App` prefix; in this project read them as `Tn*`. The
widget files are the source of truth for parameters — open the file before using an unfamiliar
parameter. Concrete usage: [examples.md](examples.md).

## The rule

If a project widget exists for the use case, use it. A raw `ElevatedButton`, `Dialog` or
`TextFormField` bypasses theming, spacing, loading, keyboard and accessibility behaviour the wrapper
handles.

| Never (directly) | Use |
|---|---|
| `ElevatedButton`, `FilledButton`, `TextButton`, `OutlinedButton` | `AppButton(type: …)` |
| `IconButton` | `AppButton(leadingIcon: …)` if it has a label, `AppIconButton` if icon-only |
| `TextField`, `TextFormField` | `AppTextField` / `AppPasswordTextField` |
| `DropdownButton` | `AppDropdown<T>` |
| `showDialog`, `Dialog`, `SimpleDialog`, `AlertDialog` | `showAppDialog` + `AppDialog` |
| `Card` | `AppCard` |
| `Switch`, `SwitchListTile` | `AppSwitch` |
| `Scaffold` (authenticated screens) | `AppScaffold` (auth screens: `AuthScaffold`) |
| `ScaffoldMessenger…showSnackBar` | `AppSnackBar.show*` |
| a file-private `_SectionHeader` | `AppSectionHeader` / `AppSubHeader` |
| `Center(child: CircularProgressIndicator())` filling a body | the house loading widget or a skeleton |

## Conventions every wrapper follows

- **Required named parameters**; strings arrive already localized. The widget takes
  `String label`; the call site passes `context.loc.x`. Call sites stay self-documenting and the
  widget stays testable.
- **Tokens only** inside the widget: `context.color`, `context.textStyle`, `SpacingStyles`,
  `RadiusStyles`, `IconSizeStyles` (see `styling-theming`).
- **Interactive widgets expose callbacks** (`onPressed`, `onTap`, `onChanged`) and never navigate or
  call controllers themselves.
- **Disabled state is explicit**: `isEnabled: false` on buttons; `onChanged: null` on switches,
  dropdowns and tiles. Read the widget to know which one it uses.
- **Accessible by default**: every icon-only control has a localized `tooltip` (its accessible
  name); picture-only choices carry a `label` for screen readers; tap targets are at least 48×48 dp;
  state is never shown by color alone.

## Buttons — `AppButton`

```dart
AppButton(
  text: context.loc.save,
  onPressed: _submit,             // required, non-nullable
  type: AppButtonType.filled,     // filled (default) | outline | text
  isLoading: isSubmitting,        // built-in spinner, blocks the tap
  isEnabled: formIsValid,         // other reasons the action is unavailable
  leadingIcon: const Icon(Icons.save_outlined),
)
```

- **Disable with `isEnabled: false`, never `onPressed: null`.**
- **`isLoading` already swaps the label for a spinner and blocks the tap.** Never wrap the button in
  your own spinner, `Row` or `IgnorePointer`, and do not also pass `isEnabled: !isLoading`.
- One `filled` button per screen or dialog: the primary action. Cancel is `outline` or `text`.
- A destructive action uses `color: context.color.error`. Outside a confirm dialog it is not the
  screen's primary filled button; inside the confirm dialog it is.
- The button unfocuses the current field on tap so the soft keyboard closes.
- Do not wrap a button in `Padding` to space it; the parent spaces its children with tokens.

Icon-only: `AppIconButton(icon: Icons.close, tooltip: context.loc.close, onPressed: _close)`.
`size` defaults to `IconSizeStyles.mediumIcon`; `color` defaults to the ambient `IconTheme`.

## Text fields — `AppTextField`, `AppPasswordTextField`

```dart
AppTextField(
  label: context.loc.emailLabel,
  controller: emailController,
  isEmail: true,
  isRequired: true,     // default true: appends '*' to the label and rejects empty
)
```

- Flags drive the built-in validators: `isRequired`, `isEmail`, `isPhoneNumber`, `isNumberOnly`,
  `isUsername`, `isPassword`.
- **`isRequired` defaults to `true`.** An optional field must pass `isRequired: false`, or the user
  sees a `*` and cannot submit empty.
- **The widget appends the `*`.** Never write it into the ARB string.
- **Custom validation: `validator: (value) => …`** (return `null` to accept or a localized message).
  Prefer it for new code. A legacy `customValidatorLogic` + `customValidatorText` pair (the caller
  computes a bool, e.g. "taken on the server") is mutually exclusive with `validator:`; reset the
  flag in `onChanged`.
- Passwords: use `AppPasswordTextField` (obscure toggle wired) with `AppPasswordStrengthIndicator`;
  never `AppTextField(isPassword: true)` by hand.

## Dropdowns — `AppDropdown<T>`

Generic over `T`, localized `label` / `hint`, `items` built from the enum with localized labels;
`onChanged: null` renders it disabled; `fullWidth: true` stretches it.

## Dialogs — `showAppDialog` + `AppDialog`

```dart
final confirmed = await showAppDialog<bool>(
  context: context,
  builder: (dialogContext) => AppDialog(child: …),
);
```

- `AppDialog` applies the project shape, border, blur, scrim and width constraint (`maxWidth`
  defaults to the tablet breakpoint; override for narrow forms). `showAppDialog` is the required
  launcher; it owns the enter/exit animation.
- A tap outside closes the dialog only after its entrance animation finished, so the second click of
  the double-click that opened it does not close it again.
- Need the route itself (to remove the dialog when the page under it changes)? Build it with the
  project's dialog-route function and push it on the root navigator; `showAppDialog` is exactly that.
- A back button inside a dialog is a close: it pops the dialog, never the page under it, and its
  tooltip is the localized "close".
- **Build labels from the `builder:`'s own context**, not the opener's, so a locale or theme change
  reaches the open dialog.
- **Rows with a label and actions wrap, never squeeze.** Use `Wrap(alignment:
  WrapAlignment.spaceBetween, …)` holding the label `Column` and a `Wrap` of buttons: one line when
  it fits, buttons under the label on a phone. A `Row` + `Expanded` overflows with longer
  translations. Never put `Flexible` / `Expanded` directly in a `Wrap` (ParentData error).
- **Widget-test every such dialog at a narrow phone size (e.g. 360×740) in the locale with the
  longest strings.**
- **An async action started in a dialog can fail after the dialog closed.** Capture
  `Navigator.of(context).context` (the navigator outlives the dialog) before the `await`, and show
  the error there when `context.mounted` is false.

A confirm helper (`AppDialog.confirm(title:, message:, confirmLabel:, isDanger:)`) is fine when the
project has one; it still goes through `showAppDialog`.

## Cards — `AppCard`

For any grouped content block. It carries the shared radius, border and shadow, and owns its inner
padding (see "Who owns the padding" in `styling-theming`): the child does not add `Padding`.
`padding: EdgeInsets.zero` is for a full-bleed child (a list, a tappable row whose ripple must reach
the edge), which then applies its own inset. Never wrap an `AppCard` in another shadow.

## Chips — `AppChip`

Tag lists, filter pills, status badges. Variants: `standard` (outlined, filled when selected),
`elevated` (filled, prominent filters / status), `suggestion` (accent outline, suggested values),
`warning` (error-colored border). A removable chip passes `onDeleted` **with a localized
`deleteTooltip`** — the delete icon's accessible name.

## Switches — `AppSwitch`

A labelled on/off row: the whole row is the tap target and the label is the accessible name, so no
tooltip is needed. `onChanged: null` disables it (e.g. while a save is in flight).

## Picture choices — `AppSelectableTile`

For options shown as pictures (a swatch, an avatar) where a text chip does not fit. The picture has
no semantics; `label` is the tooltip and what screen readers announce, with the selected state.
`onTap: null` disables. Tapping the selected tile does nothing. Outline widths come from tokens.

## Section headers — `AppSectionHeader`, `AppSubHeader`

Every heading that labels a section of a screen, card or list. Variants: `primary` (`titleMedium`,
top-level section), `secondary` (`titleSmall` bold, inside a compact card), `muted` (`labelLarge`,
muted color, between list rows). `AppSubHeader` labels a subgroup inside a section. They render text
only; **outer spacing is the caller's job**. Never a file-private `_SectionHeader`.

## Scaffolds

- `AppScaffold` for every authenticated screen: `title`, `body`, `loading`, `hasBackButton`,
  `showNavigationBar`, `showAppBar`, `actions`, `floatingActionButton`. It owns the responsive
  navigation (bar on compact widths, rail above), the loading overlay, the app bar and the page
  gutter. A hand-rolled `Scaffold` loses all of it.
- `AuthScaffold` for login / password reset: background, `SafeArea` and loading overlay, no app bar,
  no navigation.

## Feedback — `AppSnackBar`

```dart
AppSnackBar.showSuccess(context: context, message: context.loc.saved);
AppSnackBar.showError(context: context, exception: error); // helper maps it to a localized string
```

- **Prefer passing the exception**: the helper translates it through the error-mapping layer;
  a pre-baked generic message throws that specificity away. Never `message: e.toString()`.
- It takes a `BuildContext`: `if (!context.mounted) return;` after any `await`.
- From a `ref.listen` error branch, show it in a post-frame callback so it does not fire during a
  build.

## Loading, empty and error states

- Whole screen or sheet mid-write: the scaffold's `loading` flag (it shows `LoadingOverlay`).
- Long or paginated lists: a layout-matched skeleton (see `resilient-list-loading` and
  `animations`).
- Elsewhere: the project's house loading widget, sized from tokens.
- A raw `CircularProgressIndicator` survives only inside a button's `isLoading`, inline in a box of
  at most 24 dp, or as a determinate progress gauge.
- `AppErrorState`: icon, localized message, retry `AppButton` (`onPressed: () =>
  ref.invalidate(provider)`). `AppEmptyState`: illustration or icon, localized message, optional
  action. Never `Text(error.toString())`.

## Images

- One image widget that accepts **either** a full URL **or** a storage object path and resolves the
  path itself, so call sites never need to know which kind of string they hold.
- Cached, with a placeholder and an error fallback. Avatars fall back to initials.
- See `media-image-handling`.

## When no wrapper exists

1. Check `lib/presentation/widgets/` and this skill first.
2. A genuine one-off layout: compose existing project widgets inside the screen.
3. A UI role that now appears **a second time** (or a raw Material widget you would otherwise need
   for it): create the wrapper under `lib/presentation/widgets/<group>/app_<name>.dart` following
   the conventions above, and migrate the existing call sites in the same change.
4. Document it: add it to this skill and a usage example to [examples.md](examples.md).

Never invent a parallel widget for a role an existing one covers; extend it with a parameter.

## Common mistakes

1. `onPressed: null` to disable a button.
2. A hand-rolled spinner around a button that has `isLoading`.
3. Forgetting `isRequired: false` on an optional field; writing `*` into the ARB label.
4. `showDialog` / raw `Card` / raw `IconButton` with no tooltip.
5. `Row` + `Expanded` for dialog actions, untested at phone width in the longest locale.
6. Snack bar after an `await` without a `context.mounted` guard.
7. A private `_SectionHeader` per file.
8. Loading an image URL directly when the value might be a storage path.

## Related skills

- `styling-theming` — tokens, padding ownership
- `localization` — every `label:` goes through `context.loc`
- `error-handling` — exception → localized message contract
- `resilient-list-loading` — list loading / empty / error contract
- `animations` — press feedback, entrances, skeleton style
- `media-image-handling` — images, avatars
