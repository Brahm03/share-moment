import 'package:flutter/material.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';

import 'zest_widgets.dart';

class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.author,
    required this.time,
    required this.text,
    required this.likes,
    this.reply = false,
    this.avatarTone = 0,
  });

  final String author;
  final String time;
  final String text;
  final int likes;
  final bool reply;
  final int avatarTone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: reply ? 34 : 0, bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZAvatar(size: 26, tone: avatarTone),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(author, style: Z.text(12, w: FontWeight.w800)),
                    const SizedBox(width: 6),
                    Text(
                      time,
                      style: Z.text(11, w: FontWeight.w600, color: Z.ink3),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: Z.text(12.5, w: FontWeight.w500, height: 1.4),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.favorite_border, size: 13, color: Z.ink3),
                    const SizedBox(width: 4),
                    Text(
                      '$likes',
                      style: Z.text(11, w: FontWeight.w700, color: Z.ink3),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      context.l10n.reply,
                      style: Z.text(11, w: FontWeight.w800, color: Z.ink3),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Add a comment…" input with avatar.
class CommentInput extends StatelessWidget {
  const CommentInput({super.key, required this.hint});
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const ZAvatar(size: 26, tone: 0),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Z.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Z.outline, width: 2),
            ),
            child: TextField(
              style: Z.text(12.5, w: FontWeight.w600),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle: Z.text(12.5, w: FontWeight.w600, color: Z.ink3),
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                isCollapsed: true,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
