import 'package:flutter/material.dart';

enum AppLanguage {
  en('en', 'English', 'EN'),
  ru('ru', 'Русский', 'RU'),
  uz('uz', 'O‘zbekcha', 'UZ');

  const AppLanguage(this.code, this.label, this.shortLabel);

  final String code;
  final String label;
  final String shortLabel;

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) {
    for (final lang in AppLanguage.values) {
      if (lang.code == code || lang.name == code) {
        return lang;
      }
    }
    return AppLanguage.en;
  }
}
