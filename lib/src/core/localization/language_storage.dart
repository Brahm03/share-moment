import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:share_moment/src/core/localization/app_language.dart';

/// Persists the user's selected app language locally so it survives restarts,
/// works on auth screens before sign-in, and is preserved after sign-out.
class LanguageStorage {
  const LanguageStorage._();

  static const String _fileName = 'app_language.txt';

  static Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      return File('${dir.path}${Platform.pathSeparator}$_fileName');
    } catch (_) {
      return null;
    }
  }

  static Future<AppLanguage?> load() async {
    try {
      final file = await _file();
      if (file == null || !await file.exists()) return null;
      final code = (await file.readAsString()).trim();
      if (code.isEmpty) return null;
      for (final lang in AppLanguage.values) {
        if (lang.code == code || lang.name == code) {
          return lang;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(AppLanguage language) async {
    try {
      final file = await _file();
      if (file == null) return;
      await file.writeAsString(language.code, flush: true);
    } catch (_) {
      // Non-fatal: in-memory and Firestore state still stay updated.
    }
  }
}
