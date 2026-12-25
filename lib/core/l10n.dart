import 'package:flutter/widgets.dart';

extension L10n on BuildContext {
  /// Picks the English or Korean text for the current locale.
  String tr(String en, String ko) =>
      Localizations.localeOf(this).languageCode == 'ko' ? ko : en;
}
