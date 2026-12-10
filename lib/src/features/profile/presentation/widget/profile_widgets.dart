import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class ProfileBigAvatar extends StatelessWidget {
  const ProfileBigAvatar({super.key, this.photoUrl});
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(Icons.person_outline, size: 44, color: Z.artInk);

    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: Z.avatarFills[1],
        shape: BoxShape.circle,
        border: Border.all(color: Z.ink, width: 2.5),
      ),
      child: ClipOval(
        child: photoUrl != null && photoUrl!.isNotEmpty
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}

class ProfileUserAvatar extends StatelessWidget {
  const ProfileUserAvatar({
    super.key,
    this.photoUrl,
    this.size = 46,
    this.tone = 0,
  });

  final String? photoUrl;
  final double size;
  final int tone;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.person_outline,
      size: size * 0.55,
      color: Z.artInk,
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Z.avatarFills[tone % Z.avatarFills.length],
        shape: BoxShape.circle,
        border: Border.all(color: Z.ink, width: 2),
      ),
      child: ClipOval(
        child: photoUrl != null && photoUrl!.isNotEmpty
            ? Image.network(
                photoUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }
}

class ProfileStatTile extends StatelessWidget {
  const ProfileStatTile(
    this.value,
    this.label,
    this.fill,
    this.on, {
    super.key,
    this.onTap,
  });

  final String value;
  final String label;
  final Color fill;
  final Color on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ZBlock(
      radius: 16,
      lip: 3,
      fill: fill,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Text(value, style: Z.display(18, color: on)),
          Text(
            label,
            style: Z.text(10.5, w: FontWeight.w700, color: on),
          ),
        ],
      ),
    );
  }
}

class ProfileMetricRow extends StatelessWidget {
  const ProfileMetricRow(
    this.icon,
    this.tone,
    this.label,
    this.value, {
    super.key,
  });
  final IconData icon;
  final ZTone tone;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Z.fill(tone),
              shape: BoxShape.circle,
              border: Border.all(color: Z.ink, width: 2),
            ),
            child: Icon(icon, size: 15, color: Z.on(tone)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: Z.text(12.5, w: FontWeight.w800)),
          ),
          Text(value, style: Z.display(26)),
        ],
      ),
    );
  }
}

/// Живой «Total Views» владельца: сумма просмотров всех его публикаций из
/// `overall`. Обновляется в реальном времени, пока счётчики постов меняются.
class ProfileTotalViewsRow extends StatelessWidget {
  const ProfileTotalViewsRow({
    super.key,
    required this.authorUid,
    this.initialLabel = '0',
  });

  final String authorUid;

  /// Показать, пока из потока не пришло первое значение.
  final String initialLabel;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: context.read<MomentRepository>().authorTotalViewsStream(
        authorUid,
      ),
      builder: (context, snapshot) {
        final label = snapshot.hasData
            ? _formatProfileCount(snapshot.data!)
            : initialLabel;
        return ProfileMetricRow(
          Icons.visibility_outlined,
          ZTone.secondary,
          'Total Views',
          label,
        );
      },
    );
  }
}

String _formatProfileCount(int count) {
  if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
  if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
  return '$count';
}

class ProfileLinkedRow extends StatelessWidget {
  const ProfileLinkedRow(this.tone, this.icon, this.title, {super.key});
  final int tone;
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: Z.artGradient(tone * 2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Z.ink, width: 2),
            ),
            child: Icon(icon, size: 22, color: Z.artInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Z.text(13.5, w: FontWeight.w800),
            ),
          ),
          const ZChevron(),
        ],
      ),
    );
  }
}

class ProfileActivityRow extends StatelessWidget {
  const ProfileActivityRow(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Z.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileEventRow extends StatelessWidget {
  const ProfileEventRow(this.item, {super.key});
  final ProfileEventItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ZAvatar(size: 36, tone: item.tone),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: Z.text(12.5, w: FontWeight.w600, color: Z.ink2),
                children: [
                  TextSpan(
                    text: item.who,
                    style: Z.text(12.5, w: FontWeight.w800),
                  ),
                  TextSpan(text: ' ${item.verb} '),
                  TextSpan(
                    text: item.what,
                    style: Z.text(12.5, w: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ),
          Text(
            item.when,
            style: Z.text(11, w: FontWeight.w600, color: Z.ink3),
          ),
        ],
      ),
    );
  }
}

Future<void> showEditProfileSheet(
  BuildContext context, {
  required String currentName,
  required String currentBio,
  required void Function(String name, String bio) onSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _EditProfileSheet(
      currentName: currentName,
      currentBio: currentBio,
      onSave: onSave,
    ),
  );
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.currentName,
    required this.currentBio,
    required this.onSave,
  });

  final String currentName;
  final String currentBio;
  final void Function(String name, String bio) onSave;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.currentName);
    _bioCtrl = TextEditingController(text: widget.currentBio);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          0,
          14,
          MediaQuery.of(context).viewInsets.bottom + 14,
        ),
        child: ZBlock(
          radius: 28,
          fill: Z.bg,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Z.ink,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Edit Profile', style: Z.display(22)),
              const SizedBox(height: 16),
              ZField(
                label: 'Display name',
                hint: 'Your name',
                icon: Icons.person_outline,
                controller: _nameCtrl,
              ),
              const SizedBox(height: 12),
              ZField(
                label: 'Bio',
                hint: 'Setlog Creator',
                icon: Icons.edit_outlined,
                controller: _bioCtrl,
              ),
              const SizedBox(height: 18),
              ZButton(
                label: 'Save changes',
                tone: ZTone.primary,
                onTap: () {
                  widget.onSave(_nameCtrl.text, _bioCtrl.text);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
