import 'package:flutter/material.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';

import 'zest_widgets.dart';

/// A post: author row, text, media and a reaction bar.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.author,
    required this.byline,
    required this.time,
    required this.text,
    this.badge,
    this.tone = 0,
    this.icon = Icons.landscape_outlined,
    this.showFollow = false,
    this.reactions,
    this.comments,
    this.avatarTone = 0,
    this.onTap,
  });

  final String author;
  final String byline;
  final String time;
  final String text;
  final String? badge;
  final int tone;
  final int avatarTone;
  final IconData icon;
  final bool showFollow;
  final String? reactions;
  final String? comments;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Z.line2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ZAvatar(size: 36, tone: avatarTone),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Z.text(13.5, w: FontWeight.w800),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          ZBadge(badge!),
                        ],
                      ],
                    ),
                    Text(
                      '$byline · $time',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                    ),
                  ],
                ),
              ),
              if (showFollow)
                ZButton(
                  label: context.l10n.follow,
                  icon: Icons.add,
                  small: true,
                  block: false,
                )
              else
                Icon(Icons.more_horiz, size: 20, color: Z.ink2),
            ],
          ),
          const SizedBox(height: 10),
          Text(text, style: Z.text(13, w: FontWeight.w500, height: 1.45)),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: onTap,
            child: ZMedia(tone: tone, icon: icon),
          ),
          if (reactions != null || comments != null) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  reactions ?? '',
                  style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                ),
                Text(
                  comments ?? '',
                  style: Z.text(11.5, w: FontWeight.w600, color: Z.ink3),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              _Action(Icons.favorite_border, context.l10n.like),
              const SizedBox(width: 18),
              _Action(Icons.chat_bubble_outline, context.l10n.comment),
              const SizedBox(width: 18),
              _Action(Icons.share_outlined, context.l10n.share),
              const Spacer(),
              if (showFollow)
                Icon(Icons.bookmark_border, size: 18, color: Z.ink),
            ],
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Z.ink2),
        const SizedBox(width: 5),
        Text(
          label,
          style: Z.text(11.5, w: FontWeight.w700, color: Z.ink2),
        ),
      ],
    );
  }
}
