import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_language.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/features/settings/presentation/bloc/settings_bloc.dart';

/// Compact pill button for switching app language on Auth screens.
class AuthLanguageButton extends StatelessWidget {
  const AuthLanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final current = context.select<SettingsBloc, AppLanguage>(
      (bloc) => bloc.state.data.language,
    );

    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => showLanguageSheet(
            context,
            current: current,
            onSelected: (lang) =>
                context.read<SettingsBloc>().add(SettingsLanguageChanged(lang)),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Z.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Z.ink.withValues(alpha: 0.12)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.language_rounded, size: 16, color: Z.primary),
                const SizedBox(width: 6),
                Text(
                  current.shortLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: Z.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: Z.ink.withValues(alpha: 0.55),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showLanguageSheet(
  BuildContext context, {
  required AppLanguage current,
  required ValueChanged<AppLanguage> onSelected,
}) {
  final l10n = context.l10n;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Z.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Z.ink.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.chooseLanguage,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Z.ink,
                ),
              ),
              const SizedBox(height: 12),
              for (final lang in AppLanguage.values)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: lang == current
                          ? Z.primary.withValues(alpha: 0.14)
                          : Z.surface2,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      lang.shortLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: lang == current ? Z.primary : Z.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  title: Text(
                    lang.label,
                    style: TextStyle(
                      fontSize: 15,
                      color: Z.ink,
                      fontWeight:
                          lang == current ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: lang == current
                      ? Icon(Icons.check_rounded, color: Z.primary)
                      : null,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onSelected(lang);
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}
