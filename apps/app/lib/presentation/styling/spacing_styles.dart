/// The spacing scale on the 8dp grid. Spacing inside a group is always smaller than spacing between groups.
class SpacingStyles {
  /// 4: icon to its label, title to subtitle.
  static const double extraSmallSpacing = 4;

  /// 8: related items in one group, label to field.
  static const double smallSpacing = 8;

  /// 12: list-row padding, gap between rows.
  static const double compactSpacing = 12;

  /// 16: gap between elements; screen margin on a phone.
  static const double mediumSpacing = 16;

  /// 16: inner padding of a card, sheet, dialog or field. Same value as [mediumSpacing], separate purpose.
  static const double containerPadding = 16;

  /// 24: between sections of one screen.
  static const double largeSpacing = 24;

  /// 32: between major blocks.
  static const double extraLargeSpacing = 32;

  /// 48: empty, loading and error states.
  static const double hugeSpacing = 48;
}
