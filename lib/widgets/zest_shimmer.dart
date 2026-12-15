import 'package:flutter/material.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Лёгкая обёртка-скоуп для shimmer-заглушек. Анимацию выполняет [ShimmerBox],
/// поэтому здесь достаточно передать поддерево как есть — обёртка держит
/// единую точку входа и сохраняет читаемость мест вызова.
class ZShimmer extends StatelessWidget {
  const ZShimmer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Базовая прямоугольная заглушка в стиле Zest.
class ZSkeleton extends StatelessWidget {
  const ZSkeleton({super.key, this.width, this.height, this.radius = 16});

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) =>
      ShimmerBox(width: width, height: height, radius: radius);
}

/// Круглая заглушка — для аватаров и иконок.
class ZSkeletonCircle extends StatelessWidget {
  const ZSkeletonCircle({super.key, this.size = 46});

  final double size;

  @override
  Widget build(BuildContext context) =>
      ShimmerBox(width: size, height: size, radius: size / 2);
}

/// Строка «пользователь»: аватар + имя/хэндл + опциональная кнопка Follow.
class ZUserRowSkeleton extends StatelessWidget {
  const ZUserRowSkeleton({super.key, this.showButton = true});

  final bool showButton;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 22,
      lip: 3,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          const ZSkeletonCircle(size: 46),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZSkeleton(width: 140, height: 13, radius: 7),
                SizedBox(height: 8),
                ZSkeleton(width: 90, height: 11, radius: 6),
              ],
            ),
          ),
          if (showButton) ...[
            const SizedBox(width: 10),
            const ZSkeleton(width: 82, height: 34, radius: 999),
          ],
        ],
      ),
    );
  }
}

/// Список скелетонов-строк пользователей (экраны подписок, поиск).
class ZListSkeleton extends StatelessWidget {
  const ZListSkeleton({
    super.key,
    this.rows = 6,
    this.showButton = true,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 28),
  });

  final int rows;
  final bool showButton;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: padding,
      itemCount: rows,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => ZUserRowSkeleton(showButton: showButton),
    );
  }
}

/// Скелетон карточки-списка (уведомления, активные устройства): одна
/// «плита» Zest с рядами, разделёнными пунктиром.
class ZCardListSkeleton extends StatelessWidget {
  const ZCardListSkeleton({
    super.key,
    this.rows = 5,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 8),
  });

  final int rows;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: ZBlock(
        radius: 28,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            for (int i = 0; i < rows; i++) ...[
              if (i > 0) const ZDash(),
              const _ZCardRowSkeleton(),
            ],
          ],
        ),
      ),
    );
  }
}

class _ZCardRowSkeleton extends StatelessWidget {
  const _ZCardRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const ZSkeletonCircle(size: 44),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ZSkeleton(width: 150, height: 12, radius: 6),
                SizedBox(height: 8),
                ZSkeleton(width: 210, height: 10, radius: 5),
              ],
            ),
          ),
          const SizedBox(width: 10),
          const ZSkeleton(width: 44, height: 22, radius: 999),
        ],
      ),
    );
  }
}

/// Скелетон ленты: карточки-моменты в стиле [_MomentCard].
class ZFeedSkeleton extends StatelessWidget {
  const ZFeedSkeleton({super.key, this.cards = 2});

  final int cards;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Column(
      children: [
        for (int i = 0; i < cards; i++)
          Padding(
            padding: EdgeInsets.only(bottom: vk ? 8 : 10),
            child: const _ZMomentCardSkeleton(),
          ),
      ],
    );
  }
}

class _ZMomentCardSkeleton extends StatelessWidget {
  const _ZMomentCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Z.surface,
        border: vk
            ? Border(
                top: BorderSide(color: Z.cardBorder, width: 0.7),
                bottom: BorderSide(color: Z.cardBorder, width: 0.7),
              )
            : Border(
                top: BorderSide(color: Z.outline, width: 1.5),
                bottom: BorderSide(color: Z.outline, width: 2.5),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(vk ? 14 : 18),
            child: const AspectRatio(
              aspectRatio: 4 / 5,
              child: ZSkeleton(
                width: double.infinity,
                height: double.infinity,
                radius: 0,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const ZSkeleton(width: 200, height: 12, radius: 6),
          const SizedBox(height: 10),
          const Row(
            children: [
              ZSkeletonCircle(size: 28),
              SizedBox(width: 8),
              ZSkeleton(width: 110, height: 11, radius: 6),
            ],
          ),
        ],
      ),
    );
  }
}

/// Скелетон сетки моментов (3 колонки, как в профиле).
class ZGridSkeleton extends StatelessWidget {
  const ZGridSkeleton({
    super.key,
    this.items = 6,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 16),
  });

  final int items;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.72,
        ),
        itemBuilder: (_, _) => const ZSkeleton(radius: 18),
      ),
    );
  }
}

/// Скелетон шапки профиля: полоса, аватар, имя, бейдж и плитки статистики.
class ZProfileSkeleton extends StatelessWidget {
  const ZProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: ZBlock(
        radius: 28,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                const ZSkeleton(width: double.infinity, height: 74, radius: 0),
                Positioned(
                  left: 14,
                  top: 34,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Z.surface,
                      shape: BoxShape.circle,
                    ),
                    child: const ZSkeletonCircle(size: 60),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 50),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ZSkeleton(width: 170, height: 24, radius: 10),
                  SizedBox(height: 10),
                  ZSkeleton(width: 130, height: 18, radius: 999),
                  SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: ZSkeleton(height: 60, radius: 18)),
                      SizedBox(width: 8),
                      Expanded(child: ZSkeleton(height: 60, radius: 18)),
                      SizedBox(width: 8),
                      Expanded(child: ZSkeleton(height: 60, radius: 18)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
