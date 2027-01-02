import 'dart:ui' show Locale;
import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:material_ui/material_ui.dart' show LocalizationsDelegate, MaterialLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart';

/// Flutter's built-in Material/Cupertino delegates do not cover Vietnamese.
/// Keep MINAMI's UI locale as vi while using English framework chrome strings
/// as a safe fallback until dedicated framework translations are available.
class MinamiMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const MinamiMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'vi';

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(MinamiMaterialLocalizationsDelegate old) => false;
}

class MinamiCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const MinamiCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'vi';

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(MinamiCupertinoLocalizationsDelegate old) => false;
}
