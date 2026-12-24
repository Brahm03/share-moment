import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import '../../../../../widgets/zest_widgets.dart';

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: ZDash()),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: Z.secondary,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Z.outline, width: 1.5),
          ),
          child: Text(
            context.l10n.orDivider,
            style: Z.text(11, w: FontWeight.w800, color: Z.onSecondary),
          ),
        ),
        const Expanded(child: ZDash()),
      ],
    );
  }
}