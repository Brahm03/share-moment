import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/moment_view/presentation/screens/moment_post_detail_screen.dart';
import 'package:share_moment/widgets/zest_shimmer.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SuggestedProfileScreen extends StatefulWidget {
  const SuggestedProfileScreen({super.key, required this.user});

  final UserModel user;

  @override
  State<SuggestedProfileScreen> createState() => _SuggestedProfileScreenState();
}

class _SuggestedProfileScreenState extends State<SuggestedProfileScreen> {
  late final Stream<List<MomentPost>> _momentsStream;
  bool _streamCreated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_streamCreated) {
      _momentsStream = context.read<MomentRepository>().userMomentsStream(
        widget.user.uid,
        limit: 30,
      );
      _streamCreated = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: context.read<UserFirestoreService>().watchUser(widget.user.uid),
      initialData: widget.user,
      builder: (context, userSnapshot) {
        final user = userSnapshot.data ?? widget.user;
        return ZPage(
          children: [
            ZHeader(title: user.handle, showBack: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: ZBlock(
                radius: 28,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _ProfileAvatar(photoUrl: user.photoUrl, size: 76),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Z.display(22),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                user.handle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Z.text(13, color: Z.ink2),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (user.bio.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        user.bio,
                        style: Z.text(13, color: Z.ink2, height: 1.45),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _ProfileStat(
                          value: user.momentsCount,
                          label: 'Moments',
                        ),
                        const SizedBox(width: 10),
                        _ProfileStat(
                          value: user.followersCount,
                          label: 'Followers',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: Row(
                children: [
                  Icon(Icons.grid_view_rounded, size: 18, color: Z.primary),
                  const SizedBox(width: 8),
                  Text('Moments', style: Z.display(20)),
                ],
              ),
            ),
            StreamBuilder<List<MomentPost>>(
              stream: _momentsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load moments. Pull to try again.',
                      style: Z.text(13, color: Z.ink2),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const ZGridSkeleton(
                    items: 6,
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 16),
                  );
                }
                final posts = snapshot.data!;
                if (posts.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    child: Text(
                      'No moments yet.',
                      style: Z.text(13, color: Z.ink2),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: LayoutBuilder(
                    builder: (context, constraints) => GridView.builder(
                      itemCount: posts.length,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: ZLayout.gridColumns(
                              context,
                              paneWidth: constraints.maxWidth,
                            ),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.72,
                          ),
                      itemBuilder: (context, index) => _MomentTile(
                        post: posts[index],
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MomentPostDetailScreen(
                              posts: posts,
                              initialIndex: index,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({required this.photoUrl, required this.size});

  final String? photoUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Z.outline, width: 2),
      ),
      child: ClipOval(
        child: url.isEmpty
            ? ColoredBox(
                color: Z.primarySoft,
                child: Icon(Icons.person_outline, color: Z.onPrimarySoft),
              )
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                errorWidget: (_, _, _) => ColoredBox(
                  color: Z.primarySoft,
                  child: Icon(Icons.person_outline, color: Z.onPrimarySoft),
                ),
              ),
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$value', style: Z.display(16)),
        Text(label, style: Z.text(10.5, color: Z.ink2)),
      ],
    );
  }
}

class _MomentTile extends StatelessWidget {
  const _MomentTile({required this.post, required this.onTap});

  final MomentPost post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 18,
      padding: const EdgeInsets.all(4),
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (post.fileUrl.isNotEmpty)
              CachedNetworkImage(imageUrl: post.fileUrl, fit: BoxFit.cover)
            else
              ColoredBox(
                color: Z.primarySoft,
                child: Icon(Icons.photo_outlined, color: Z.onPrimarySoft),
              ),
            if (post.description.trim().isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(6, 18, 6, 6),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xCC111827)],
                    ),
                  ),
                  child: Text(
                    post.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Z.text(10, w: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ),
            if (post.isCarousel)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Z.inverse,
                    shape: BoxShape.circle,
                    border: Border.all(color: Z.surface, width: 1.5),
                  ),
                  child: Icon(
                    Icons.photo_library_rounded,
                    size: 12,
                    color: Z.onInverse,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
