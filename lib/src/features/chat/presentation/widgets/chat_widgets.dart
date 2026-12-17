import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/widgets/shimmer_box.dart';

/// Круглый аватар собеседника с кэшированием: фото из профиля, а если его нет —
/// мягкая пастельная заливка со «силуэтом», как у остальных аватаров приложения.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, this.photoUrl, this.size = 48, this.tone = 0});

  final String? photoUrl;
  final double size;
  final int tone;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final radius = vk ? size * 0.28 : size / 2;
    final fallback = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: Z.artInk,
    );
    final url = photoUrl?.trim() ?? '';

    final image = url.isNotEmpty
        ? CachedNetworkImage(
            imageUrl: url,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (_, _) =>
                ShimmerBox(width: size, height: size, radius: radius),
            errorWidget: (_, _, _) => fallback,
          )
        : fallback;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[tone.abs() % Z.avatarFills.length],
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(radius) : null,
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : 2,
        ),
      ),
      child: vk
          ? ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: image,
            )
          : ClipOval(child: image),
    );
  }
}

/// Собирает «меня» как участника переписки с приоритетом актуального профиля
/// из [ProfileBloc] (включая обновлённый аватар из Firestore).
ChatMember currentChatMember(BuildContext context) {
  final user = FirebaseAuth.instance.currentUser;
  final profile = context.read<ProfileBloc>().state.data;

  final name = profile.displayName.trim().isNotEmpty
      ? profile.displayName.trim()
      : user.displayNameOrFallback;
  final handle =
      profile.handle.trim().isNotEmpty && profile.handle != '@setlog'
      ? profile.handle.trim()
      : user.handle;
  final profilePhoto = profile.photoUrl?.trim() ?? '';
  final photoUrl = profilePhoto.isNotEmpty ? profilePhoto : user?.photoURL;

  return ChatMember(
    uid: user?.uid ?? profile.uid,
    displayName: name,
    handle: handle,
    photoUrl: photoUrl,
  );
}

/// Компактное время для строки диалога: `now`, `12m`, `5h`, `Yesterday`,
/// `Mon`, а дальше — дата.
String formatChatTime(DateTime? time) {
  if (time == null) return '';
  final now = DateTime.now();
  final local = time.toLocal();
  final diff = now.difference(local);

  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (local.year == now.year &&
      local.month == now.month &&
      local.day == now.day) {
    return '${diff.inHours}h';
  }

  final yesterday = now.subtract(const Duration(days: 1));
  if (local.year == yesterday.year &&
      local.month == yesterday.month &&
      local.day == yesterday.day) {
    return 'Yesterday';
  }
  if (diff.inDays < 7) return DateFormat('EEE').format(local);
  return DateFormat('dd.MM.yy').format(local);
}

/// Время под «пузырём» сообщения: `HH:mm`.
String formatMessageTime(DateTime? time) =>
    time == null ? '' : DateFormat('HH:mm').format(time.toLocal());

/// Проверяет, относятся ли две даты к одному календарному дню.
bool isSameCalendarDay(DateTime? a, DateTime? b) {
  if (a == null || b == null) return true;
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}

/// Подпись разделителя дат внутри переписки: `Today`, `Yesterday`, `13 Dec`.
String formatChatDateDivider(DateTime time) {
  final now = DateTime.now();
  final local = time.toLocal();
  if (isSameCalendarDay(local, now)) return 'Today';
  final yesterday = now.subtract(const Duration(days: 1));
  if (isSameCalendarDay(local, yesterday)) return 'Yesterday';
  if (local.year == now.year) return DateFormat('d MMM').format(local);
  return DateFormat('d MMM yyyy').format(local);
}
