import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/chat/model/chat_conversation.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';

/// Круглый аватар собеседника: фото из профиля, а если его нет — мягкая
/// пастельная заливка со «силуэтом», как у остальных аватаров приложения.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, this.photoUrl, this.size = 48, this.tone = 0});

  final String? photoUrl;
  final double size;
  final int tone;

  @override
  Widget build(BuildContext context) {
    final vk = Z.isVk;
    final fallback = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: Z.artInk,
    );

    final image = photoUrl != null && photoUrl!.isNotEmpty
        ? Image.network(
            photoUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          )
        : fallback;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[tone % Z.avatarFills.length],
        shape: vk ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: vk ? BorderRadius.circular(size * 0.28) : null,
        border: Border.all(
          color: vk ? Z.cardBorder : Z.outline,
          width: vk ? 0.8 : 2,
        ),
      ),
      child: vk
          ? ClipRRect(
              borderRadius: BorderRadius.circular(size * 0.28),
              child: image,
            )
          : ClipOval(child: image),
    );
  }
}

/// Собирает «меня» как участника переписки из текущего пользователя и
/// профиля, чтобы имя и аватар в чате совпадали с тем, что видит собеседник.
ChatMember currentChatMember(BuildContext context) {
  final user = FirebaseAuth.instance.currentUser;
  var name = user?.displayName ?? '';
  if (name.trim().isEmpty) {
    final profileName = context.read<ProfileBloc>().state.data.displayName;
    if (profileName.trim().isNotEmpty) name = profileName;
  }
  if (name.trim().isEmpty) name = user.displayNameOrFallback;

  return ChatMember(
    uid: user?.uid ?? '',
    displayName: name,
    handle: user.handle,
    photoUrl: user?.photoURL,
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
