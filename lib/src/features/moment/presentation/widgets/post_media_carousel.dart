import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/widgets/shimmer_box.dart';

/// Свайпаемая карусель фотографий поста.
///
/// Для одного фото показывает обычную картинку без счётчика, для нескольких —
/// горизонтальный [PageView] со счётчиком `1 / N` в стиле `Z` (Zest).
class PostMediaCarousel extends StatefulWidget {
  const PostMediaCarousel({
    super.key,
    required this.urls,
    this.fit = BoxFit.cover,
    this.counterAlignment = Alignment.topLeft,
    this.counterInset = const EdgeInsets.all(10),
  });

  /// Фотографии поста по порядку (обложка — первая).
  final List<String> urls;

  final BoxFit fit;

  /// Куда прижат счётчик `1 / N`. По умолчанию — верхний левый угол.
  final Alignment counterAlignment;
  final EdgeInsets counterInset;

  @override
  State<PostMediaCarousel> createState() => _PostMediaCarouselState();
}

class _PostMediaCarouselState extends State<PostMediaCarousel> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .toList(growable: false);

    if (urls.isEmpty) return const SizedBox.shrink();
    if (urls.length == 1) {
      return _Photo(url: urls.first, fit: widget.fit);
    }

    final safeIndex = _index.clamp(0, urls.length - 1);

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: urls.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => _Photo(url: urls[i], fit: widget.fit),
        ),
        Align(
          alignment: widget.counterAlignment,
          child: Padding(
            padding: widget.counterInset,
            child: _CounterPill(current: safeIndex + 1, total: urls.length),
          ),
        ),
      ],
    );
  }
}

/// Одна фотография карусели с shimmer-плейсхолдером.
class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.fit});

  final String url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      placeholder: (_, _) => const ShimmerBox(radius: 0),
      errorWidget: (_, _, error) {
        debugPrint('Moment image failed: url=$url, error=$error');
        return const ColoredBox(
          color: Color(0xFF0A0E17),
          child: Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: Colors.white38,
              size: 34,
            ),
          ),
        );
      },
    );
  }
}

/// Компактный «стеклянный» счётчик фотографий (`1 / N`).
class _CounterPill extends StatelessWidget {
  const _CounterPill({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.photo_library_rounded,
            size: 12,
            color: Colors.white,
          ),
          const SizedBox(width: 4),
          Text(
            '$current / $total',
            style: Z.text(11, w: FontWeight.w800, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
