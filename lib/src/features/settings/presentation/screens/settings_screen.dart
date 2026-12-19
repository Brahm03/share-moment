import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/features/settings/presentation/widget/settings_board.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Отдельный экран настроек.
///
/// Раньше блок настроек шёл прямо в странице профиля и визуально сливался с её
/// содержимым. Теперь профиль даёт только кнопку входа, а сами настройки живут
/// на собственном экране.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.canvas,
      body: ZPage(
        children: [
          ZHeader(title: context.l10n.settingsTitle, showBack: true),
          const SizedBox(height: 6),
          const SettingsBoard(),
        ],
      ),
    );
  }
}
