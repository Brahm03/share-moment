import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';

import '../../../../../widgets/zest_widgets.dart';

/// Детальный экран конкретной записи ленты.
class MomentPostDetailScreen extends StatelessWidget {
  const MomentPostDetailScreen({super.key, required this.post});

  final MomentPost post;

  @override
  Widget build(BuildContext context) {
    final author = post.authorName.trim().isNotEmpty
        ? post.authorName.trim()
        : post.userId.isNotEmpty
            ? post.userId
            : 'Автор';

    return Scaffold(
      backgroundColor: Z.bg,
      body: ZPage(
        children: [
          const ZHeader(
            title: 'Moment',
            showBack: true,
            actions: [ZIconButton(icon: Icons.search)],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: ZBlock(
              radius: 26,
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AspectRatio(
                      aspectRatio: 4 / 5,
                      child: post.fileUrl.isEmpty
                          ? const _ImageUnavailable()
                          : Image.network(
                              post.fileUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                debugPrint(
                                  'Moment image failed: post=${post.id}, '
                                  'url=${post.fileUrl}, error=$error',
                                );
                                return const _ImageUnavailable();
                              },
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              },
                            ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const ZAvatar(size: 42, tone: 1),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Z.display(19),
                                  ),
                                  if (post.uploadedTime != null)
                                    Text(
                                      DateFormat('dd.MM.yyyy HH:mm')
                                          .format(post.uploadedTime!.toLocal()),
                                      style: Z.text(
                                        12,
                                        w: FontWeight.w600,
                                        color: Z.ink2,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const ZIconButton(
                              icon: Icons.more_horiz,
                              size: 36,
                              iconSize: 19,
                            ),
                          ],
                        ),
                        if (post.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            post.description.trim(),
                            style: Z.text(15, w: FontWeight.w600, height: 1.4),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageUnavailable extends StatelessWidget {
  const _ImageUnavailable();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Z.primarySoft,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.broken_image_outlined, size: 40, color: Z.ink2),
          const SizedBox(height: 8),
          Text(
            'Фото недоступно',
            style: Z.text(13, w: FontWeight.w700, color: Z.ink2),
          ),
        ],
      ),
    );
  }
}
