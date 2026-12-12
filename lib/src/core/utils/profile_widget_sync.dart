import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';
import 'package:share_moment/src/features/moment/repository/moment_repository.dart';
import 'package:share_moment/src/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:share_moment/src/features/profile/repository/profile_repository.dart';

/// Потоковая синхронизация профиля с home-screen виджетами («explore channel»).
///
/// Слушает живые потоки данных — состояние [ProfileBloc] (имя, подписчики,
/// подписки, аватар) и `authorTotalViewsStream` (живая сумма просмотров) — и при
/// каждом изменении отправляет свежие значения в native через MethodChannel.
/// Поэтому виджет обновляется по мере поступления данных, а не только при
/// открытии профиля.
class ProfileWidgetSync {
  ProfileWidgetSync({
    required ProfileBloc profileBloc,
    required MomentRepository momentRepository,
  })  : _bloc = profileBloc,
        _moments = momentRepository;

  final ProfileBloc _bloc;
  final MomentRepository _moments;

  StreamSubscription<ProfileState>? _profileSub;
  StreamSubscription<int>? _viewsSub;
  Timer? _debounce;

  User? _user;
  ProfileData _profile = const ProfileData();
  int? _totalViews;

  /// Начинает слушать изменения для пользователя [user].
  void start(User user) {
    stop();
    _user = user;
    _profile = _bloc.state.data;

    _profileSub = _bloc.stream.listen((state) {
      _profile = state.data;
      _schedule();
    });

    _viewsSub = _moments.authorTotalViewsStream(user.uid).listen(
      (views) {
        _totalViews = views;
        _schedule();
      },
      onError: (_) {},
    );

    // Первый пуш сразу — не ждём сети.
    _push();
  }

  void stop() {
    _profileSub?.cancel();
    _viewsSub?.cancel();
    _debounce?.cancel();
    _profileSub = null;
    _viewsSub = null;
    _debounce = null;
    _totalViews = null;
  }

  /// Склеивает частые эмиссии в один пуш, чтобы не дёргать канал лишний раз.
  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _push);
  }

  void _push() {
    final user = _user;
    if (user == null) return;

    final profile = _profile;
    final name = profile.displayName.isNotEmpty
        ? profile.displayName
        : (user.displayName ?? 'Setlog User');
    final uploads = profile.uploads;
    final totalViews =
        _totalViews ?? (int.tryParse(profile.totalViews) ?? 0);

    NativeBridgeService.getNativeGreeting(
      name,
      int.tryParse(profile.followers) ?? 0,
      int.tryParse(profile.following) ?? 0,
      uploads,
      totalViews,
      photoUrl: profile.photoUrl ?? user.photoURL,
      bannerUrl: profile.bannerUrl,
      bannerColor: profile.bannerColor,
    );
  }
}
