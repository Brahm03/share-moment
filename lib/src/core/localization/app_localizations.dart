import 'package:flutter/material.dart';
import 'package:share_moment/src/core/localization/app_language.dart';

class AppLocalizations {
  const AppLocalizations(this.language);

  final AppLanguage language;

  static AppLocalizations of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLocaleScope>();
    return AppLocalizations(scope?.language ?? AppLanguage.en);
  }

  String _t({
    required String en,
    required String ru,
    required String uz,
  }) {
    switch (language) {
      case AppLanguage.en:
        return en;
      case AppLanguage.ru:
        return ru;
      case AppLanguage.uz:
        return uz;
    }
  }

  // Common
  String get cancel => _t(en: 'Cancel', ru: 'Отмена', uz: 'Bekor qilish');
  String get ok => _t(en: 'OK', ru: 'ОК', uz: 'OK');
  String get retry => _t(en: 'Retry', ru: 'Повторить', uz: 'Qayta urinish');
  String get delete => _t(en: 'Delete', ru: 'Удалить', uz: 'O‘chirish');
  String get edit => _t(en: 'Edit', ru: 'Редактировать', uz: 'Tahrirlash');
  String get save => _t(en: 'Save', ru: 'Сохранить', uz: 'Saqlash');
  String get share => _t(en: 'Share', ru: 'Поделиться', uz: 'Ulashish');
  String get close => _t(en: 'Close', ru: 'Закрыть', uz: 'Yopish');
  String get done => _t(en: 'Done', ru: 'Готово', uz: 'Tayyor');
  String get search => _t(en: 'Search', ru: 'Поиск', uz: 'Qidirish');
  String get reply => _t(en: 'Reply', ru: 'Ответить', uz: 'Javob berish');
  String get like => _t(en: 'Like', ru: 'Нравится', uz: 'Yoqdi');
  String get comment => _t(en: 'Comment', ru: 'Комментарий', uz: 'Izoh');
  String get follow => _t(en: 'Follow', ru: 'Подписаться', uz: 'Obuna bo‘lish');
  String get following => _t(en: 'Following', ru: 'Подписки', uz: 'Obunalar');
  String get followers => _t(en: 'Followers', ru: 'Подписчики', uz: 'Obunachilar');
  String get unblock => _t(en: 'Unblock', ru: 'Разблокировать', uz: 'Blokdan chiqarish');
  String get copyText => _t(en: 'Copy text', ru: 'Скопировать текст', uz: 'Matnni nusxalash');
  String get copyLink => _t(en: 'Copy link', ru: 'Скопировать ссылку', uz: 'Havolani nusxalash');
  String get otherApps => _t(en: 'Other apps', ru: 'Другие приложения', uz: 'Boshqa ilovalar');
  String get send => _t(en: 'Send', ru: 'Отправить', uz: 'Yuborish');
  String get sent => _t(en: 'Sent', ru: 'Отправлено', uz: 'Yuborildi');
  String get gallery => _t(en: 'Gallery', ru: 'Галерея', uz: 'Galereya');
  String get camera => _t(en: 'Camera', ru: 'Камера', uz: 'Kamera');
  String get files => _t(en: 'Files', ru: 'Файлы', uz: 'Fayllar');
  String get copied => _t(en: 'Copied', ru: 'Скопировано', uz: 'Nusxalandi');
  String get linkCopied => _t(
        en: 'Link copied',
        ru: 'Ссылка скопирована',
        uz: 'Havola nusxalandi',
      );
  String get remove => _t(en: 'Remove', ru: 'Убрать', uz: 'Chiqarish');

  // Relative time
  String get justNow => _t(en: 'just now', ru: 'только что', uz: 'hozirgina');
  String get justNowCap => _t(en: 'Just now', ru: 'Только что', uz: 'Hozirgina');
  String get yesterday => _t(en: 'yesterday', ru: 'вчера', uz: 'kecha');
  String get activeNow => _t(en: 'Active now', ru: 'В сети сейчас', uz: 'Hozir faol');

  String minutesAgo(int m) => _t(
        en: '$m ${m == 1 ? 'minute' : 'minutes'} ago',
        ru: '$m мин. назад',
        uz: '$m daqiqa oldin',
      );
  String hoursAgo(int h) => _t(
        en: '$h ${h == 1 ? 'hour' : 'hours'} ago',
        ru: '$h ч. назад',
        uz: '$h soat oldin',
      );
  String daysAgo(int d) => _t(
        en: '$d ${d == 1 ? 'day' : 'days'} ago',
        ru: '$d дн. назад',
        uz: '$d kun oldin',
      );
  String minutesShortAgo(int m) => _t(
        en: '${m}m ago',
        ru: '$m мин назад',
        uz: '$m daq oldin',
      );
  String hoursShortAgo(int h) => _t(
        en: '${h}h ago',
        ru: '$h ч назад',
        uz: '$h soat oldin',
      );
  String daysShortAgo(int d) => _t(
        en: '${d}d ago',
        ru: '$d д назад',
        uz: '$d kun oldin',
      );
  String lastWeekday(String weekday) => _t(
        en: 'last $weekday',
        ru: 'в прош. $weekday',
        uz: 'o‘tgan $weekday',
      );

  // Navigation
  String get navFeed => _t(en: 'Feed', ru: 'Лента', uz: 'Lenta');
  String get navExplore => _t(en: 'Explore', ru: 'Обзор', uz: 'Kashf etish');
  String get navChat => _t(en: 'Chat', ru: 'Чаты', uz: 'Chat');
  String get navProfile => _t(en: 'Profile', ru: 'Профиль', uz: 'Profil');
  String get newMoment => _t(en: 'New moment', ru: 'Новый момент', uz: 'Yangi lahza');

  // Language
  String get languageTitle => _t(
        en: 'Language',
        ru: 'Язык',
        uz: 'Til',
      );
  String get languageSubtitle => _t(
        en: 'Choose app language',
        ru: 'Выберите язык приложения',
        uz: 'Ilova tilini tanlang',
      );
  String get chooseLanguage => _t(
        en: 'Choose language',
        ru: 'Выберите язык',
        uz: 'Tilni tanlang',
      );

  // Auth & Splash
  String get splashTagline => _t(
        en: 'Share moments that matter',
        ru: 'Делитесь важными моментами',
        uz: 'Muhim lahzalarni ulashing',
      );
  String get welcomeBack => _t(
        en: 'Welcome back',
        ru: 'С возвращением',
        uz: 'Xush kelibsiz',
      );
  String get signInSubtitle => _t(
        en: 'Sign in to continue sharing moments with friends',
        ru: 'Войдите, чтобы делиться моментами с друзьями',
        uz: 'Do‘stlar bilan lahzalarni ulashish uchun kiring',
      );
  String get createAccount => _t(
        en: 'Create account',
        ru: 'Создать аккаунт',
        uz: 'Hisob yaratish',
      );
  String get signUpSubtitle => _t(
        en: 'Join Share Moment and share your day',
        ru: 'Присоединяйтесь к Share Moment и делитесь днём',
        uz: 'Share Moment ga qo‘shiling va kuningizni ulashing',
      );
  String get emailLabel => _t(
        en: 'Email address',
        ru: 'Электронная почта',
        uz: 'Email manzil',
      );
  String get passwordLabel => _t(
        en: 'Password',
        ru: 'Пароль',
        uz: 'Parol',
      );
  String get confirmPasswordLabel => _t(
        en: 'Confirm password',
        ru: 'Подтвердите пароль',
        uz: 'Parolni tasdiqlang',
      );
  String get usernameLabel => _t(
        en: 'Username',
        ru: 'Имя пользователя',
        uz: 'Foydalanuvchi nomi',
      );
  String get signInButton => _t(
        en: 'Sign In',
        ru: 'Войти',
        uz: 'Kirish',
      );
  String get signUpButton => _t(
        en: 'Sign Up',
        ru: 'Зарегистрироваться',
        uz: 'Ro‘yxatdan o‘tish',
      );
  String get noAccountPrompt => _t(
        en: 'Don’t have an account?',
        ru: 'Нет аккаунта?',
        uz: 'Hisobingiz yo‘qmi?',
      );
  String get haveAccountPrompt => _t(
        en: 'Already have an account?',
        ru: 'Уже есть аккаунт?',
        uz: 'Hisobingiz bormi?',
      );
  String get orDivider => _t(en: 'or', ru: 'или', uz: 'yoki');
  String get orContinueWith => _t(
        en: 'or continue with',
        ru: 'или продолжите через',
        uz: 'yoki quyidagi orqali davom eting',
      );
  String get continueWithGoogle => _t(
        en: 'Continue with Google',
        ru: 'Продолжить с Google',
        uz: 'Google orqali davom etish',
      );
  String get continueWithFacebook => _t(
        en: 'Continue with Facebook',
        ru: 'Продолжить с Facebook',
        uz: 'Facebook orqali davom etish',
      );
  String get invalidEmailError => _t(
        en: 'Enter a valid email address',
        ru: 'Введите корректный email',
        uz: 'To‘g‘ri email kiriting',
      );
  String get shortPasswordError => _t(
        en: 'Password must be at least 6 characters',
        ru: 'Пароль должен быть не менее 6 символов',
        uz: 'Parol kamida 6 ta belgidan iborat bo‘lsin',
      );
  String get passwordMismatchError => _t(
        en: 'Passwords do not match',
        ru: 'Пароли не совпадают',
        uz: 'Parollar mos kelmadi',
      );
  String get invalidUsernameError => _t(
        en: 'Username must be 3–24 characters (a-z, 0-9, ., _)',
        ru: 'Имя пользователя: 3–24 символа (a-z, 0-9, ., _)',
        uz: 'Username 3–24 ta belgidan iborat bo‘lsin (a-z, 0-9, ., _)',
      );
  String get sessionEndedTitle => _t(
        en: 'Session ended',
        ru: 'Сессия завершена',
        uz: 'Sessiya yakunlandi',
      );
  String get sessionEndedBody => _t(
        en: 'Your session on this device was ended from another device.',
        ru: 'Сессия на этом устройстве была завершена с другого устройства.',
        uz: 'Bu qurilmadagi sessiya boshqa qurilmadan yakunlandi.',
      );

  // Settings
  String get settingsTitle => _t(
        en: 'Settings',
        ru: 'Настройки',
        uz: 'Sozlamalar',
      );
  String get pushNotificationsTitle => _t(
        en: 'Push Notifications',
        ru: 'Push-уведомления',
        uz: 'Push-bildirishnomalar',
      );
  String get pushNotificationsSub => _t(
        en: 'Get alerts when friends comment on your moments',
        ru: 'Уведомления, когда друзья комментируют ваши моменты',
        uz: 'Do‘stlar lahzalaringizga izoh qoldirganda xabar oling',
      );
  String get comingSoonTitle => _t(
        en: 'Coming soon',
        ru: 'Скоро',
        uz: 'Tez orada',
      );
  String get comingSoonMessage => _t(
        en: 'This feature will be added in upcoming updates.',
        ru: 'Эта функция появится в следующих обновлениях.',
        uz: 'Bu funksiya keyingi yangilanishlarda qo‘shiladi.',
      );
  String get comingSoonOk => _t(
        en: 'Got it',
        ru: 'Понятно',
        uz: 'Tushunarli',
      );
  String get liquidGlassTitle => _t(
        en: 'Liquid Glass Navbar',
        ru: 'Стеклянная панель навигации',
        uz: 'Shaffof navigatsiya paneli',
      );
  String get liquidGlassSub => _t(
        en: 'Frosted glass bottom navigation with live blur',
        ru: 'Матовая нижняя панель с живым размытием',
        uz: 'Jonli xiralashtirish bilan pastki navigatsiya paneli',
      );
  String get bottomNavTitle => _t(
        en: 'Bottom Navigation',
        ru: 'Нижняя навигация',
        uz: 'Pastki navigatsiya',
      );
  String get bottomNavSub => _t(
        en: 'Show tab names under the icons or icons only',
        ru: 'Показывать подписи под иконками или только иконки',
        uz: 'Belgi ostida nomlarni ko‘rsatish yoki faqat belgilar',
      );
  String get bottomNavSheetSub => _t(
        en: 'Show tab names under the icons, or keep it icon-only',
        ru: 'Показывать подписи под иконками или оставить только иконки',
        uz: 'Belgi ostida nomlarni ko‘rsatish yoki faqat belgilarni qoldirish',
      );
  String get iconsOnlyTitle => _t(
        en: 'Icons only',
        ru: 'Только иконки',
        uz: 'Faqat belgilar',
      );
  String get iconsOnlySub => _t(
        en: 'Just the glyphs — a wider, cleaner dock',
        ru: 'Только иконки — более чистая и компактная панель',
        uz: 'Faqat belgilar — kengroq va sodda panel',
      );
  String get iconsAndTextTitle => _t(
        en: 'Icons + text',
        ru: 'Иконки + текст',
        uz: 'Belgilar + matn',
      );
  String get iconsAndTextSub => _t(
        en: 'Tab names under each icon',
        ru: 'Названия вкладок под каждой иконкой',
        uz: 'Har bir belgi ostida bo‘lim nomi',
      );
  String get appearanceTitle => _t(
        en: 'Appearance',
        ru: 'Оформление',
        uz: 'Ko‘rinish',
      );
  String get appearanceSub => _t(
        en: 'System, light or dark theme',
        ru: 'Системная, светлая или тёмная тема',
        uz: 'Tizim, yorug‘ yoki qorong‘i mavzu',
      );
  String get appearanceSheetSub => _t(
        en: 'Choose how the app looks on this device',
        ru: 'Выберите внешний вид приложения на этом устройстве',
        uz: 'Ilovaning ushbu qurilmadagi ko‘rinishini tanlang',
      );
  String get appLogoTitle => _t(
        en: 'App Logo',
        ru: 'Логотип приложения',
        uz: 'Ilova logotipi',
      );
  String get appLogoSub => _t(
        en: 'Pick the logo style shown across the app',
        ru: 'Выберите стиль логотипа приложения',
        uz: 'Ilova bo‘ylab ko‘rinadigan logotip uslubini tanlang',
      );
  String get appLogoSheetSub => _t(
        en: 'Choose the logo style shown across the app',
        ru: 'Выберите стиль логотипа, отображаемый в приложении',
        uz: 'Ilovada ko‘rinadigan logotip uslubini tanlang',
      );
  String get appDesignTitle => _t(
        en: 'App Design',
        ru: 'Дизайн приложения',
        uz: 'Ilova dizayni',
      );
  String get appDesignSub => _t(
        en: 'Switch the whole app style',
        ru: 'Переключить общий стиль приложения',
        uz: 'Butun ilova uslubini almashtirish',
      );
  String get appDesignSheetSub => _t(
        en: 'Pick the overall style of the app',
        ru: 'Выберите общий стиль приложения',
        uz: 'Ilovaning umumiy uslubini tanlang',
      );
  String get themeSystem => _t(
        en: 'System',
        ru: 'Система',
        uz: 'Tizim',
      );
  String get themeLight => _t(
        en: 'Light',
        ru: 'Светлая',
        uz: 'Yorug‘',
      );
  String get themeDark => _t(
        en: 'Dark',
        ru: 'Тёмная',
        uz: 'Qorong‘i',
      );
  String get navLabels => _t(
        en: 'Labels',
        ru: 'С подписями',
        uz: 'Nomlar bilan',
      );
  String get navIconsOnly => _t(
        en: 'Icons',
        ru: 'Только иконки',
        uz: 'Faqat belgilar',
      );
  String get connectedAccountsTitle => _t(
        en: 'Connected Accounts',
        ru: 'Связанные аккаунты',
        uz: 'Ulangan hisoblar',
      );
  String get connectedAccountsSub => _t(
        en: 'Active sign-in methods for your profile',
        ru: 'Активные способы входа в ваш профиль',
        uz: 'Profilingizga kirish usullari',
      );
  String get noConnectedAccounts => _t(
        en: 'No connected accounts found.',
        ru: 'Связанные аккаунты не найдены.',
        uz: 'Ulangan hisoblar topilmadi.',
      );
  String get activeDevicesTitle => _t(
        en: 'Active Devices',
        ru: 'Активные устройства',
        uz: 'Faol qurilmalar',
      );
  String get activeDevicesSub => _t(
        en: 'Manage phones logged in to your account',
        ru: 'Управление устройствами, с которых выполнен вход',
        uz: 'Hisobingizga kirilgan qurilmalarni boshqarish',
      );
  String deviceCount(int count) => _t(
        en: count == 1 ? '1 device' : '$count devices',
        ru: count == 1 ? '1 устройство' : '$count устр.',
        uz: '$count qurilma',
      );
  String get privateAccountTitle => _t(
        en: 'Private Account',
        ru: 'Закрытый аккаунт',
        uz: 'Yopiq profil',
      );
  String get privateAccountSub => _t(
        en: 'Only approved followers can view your feed',
        ru: 'Только одобренные подписчики видят вашу ленту',
        uz: 'Lentangizni faqat tasdiqlangan obunachilar ko‘radi',
      );
  String get blockedUsersTitle => _t(
        en: 'Blocked Users',
        ru: 'Заблокированные',
        uz: 'Bloklanganlar',
      );
  String get blockedUsersSub => _t(
        en: 'Manage blocked profiles and hidden tags',
        ru: 'Управление заблокированными профилями и тегами',
        uz: 'Bloklangan profillar va yashirin teglarni boshqarish',
      );
  String accountsCount(int count) => _t(
        en: '$count accounts',
        ru: '$count акк.',
        uz: '$count hisob',
      );
  String get noBlockedUsers => _t(
        en: 'No blocked users.',
        ru: 'Заблокированных пользователей нет.',
        uz: 'Bloklangan foydalanuvchilar yo‘q.',
      );
  String get signOut => _t(
        en: 'Sign Out',
        ru: 'Выйти',
        uz: 'Chiqish',
      );
  String signOutSub(String handle) => _t(
        en: 'Log out from $handle on this device',
        ru: 'Выйти из $handle на этом устройстве',
        uz: 'Bu qurilmada $handle hisobidan chiqish',
      );
  String get signOutConfirmTitle => _t(
        en: 'Sign out?',
        ru: 'Выйти из аккаунта?',
        uz: 'Hisobdan chiqasizmi?',
      );
  String get signOutConfirmMessage => _t(
        en: 'Are you sure you want to sign out? You will need to sign in again to access your account.',
        ru: 'Вы уверены, что хотите выйти? Для доступа к аккаунту потребуется войти снова.',
        uz: 'Chiqishni xohlaysizmi? Hisobingizga kirish uchun qayta login qilishingiz kerak bo‘ladi.',
      );
  String get activeDevicesHint => _t(
        en: 'All devices signed in to your account. Removing an unknown device signs it out automatically.',
        ru: 'Все устройства, на которых выполнен вход в ваш аккаунт. Незнакомое устройство выйдет автоматически.',
        uz: 'Hisobingizga kirilgan barcha qurilmalar ro‘yxati. Notanish qurilmani chiqarib yuborsangiz, u avtomatik hisobdan chiqadi.',
      );
  String get noActiveDevices => _t(
        en: 'No active devices found',
        ru: 'Активные устройства не найдены',
        uz: 'Faol qurilmalar topilmadi',
      );
  String get thisDeviceBadge => _t(
        en: 'This device',
        ru: 'Это устройство',
        uz: 'Shu qurilma',
      );
  String get logOutDeviceTooltip => _t(
        en: 'Log out device',
        ru: 'Выйти на устройстве',
        uz: 'Qurilmadan chiqarish',
      );
  String get removeDeviceTitle => _t(
        en: 'Log out device?',
        ru: 'Выйти на устройстве?',
        uz: 'Qurilmani chiqarib yuborish?',
      );
  String removeDeviceBody(String name) => _t(
        en: 'Your account on $name will be signed out automatically.',
        ru: 'Выход из аккаунта на устройстве $name произойдёт автоматически.',
        uz: '$name qurilmasidagi hisobingizdan avtomatik chiqib ketiladi.',
      );
  String deviceRemoved(String name) => _t(
        en: '$name was signed out',
        ru: 'Устройство $name отключено',
        uz: '$name hisobdan chiqarildi',
      );
  String removeDeviceFailed(String error) => _t(
        en: 'Could not end session: $error',
        ru: 'Не удалось завершить сессию: $error',
        uz: 'Sessiyani yakunlab bo‘lmadi: $error',
      );

  // Feed, Explore, Search
  String get feedSearchHint => _t(
        en: 'Search creators, tags, or moments',
        ru: 'Поиск авторов, тегов и моментов',
        uz: 'Mualliflar, teglar yoki lahzalarni qidirish',
      );
  String get exploreSearchHint => _t(
        en: 'Search: caption, author, #tag or music',
        ru: 'Поиск: описание, автор, #хештег или музыка',
        uz: 'Qidirish: tavsif, muallif, #heshteg yoki musiqa',
      );
  String get tabFollowing => _t(
        en: 'Following',
        ru: 'Подписки',
        uz: 'Obunalar',
      );
  String get tabDiscover => _t(
        en: 'Discover',
        ru: 'Рекомендации',
        uz: 'Kashf etish',
      );
  String get feedLoadFailed => _t(
        en: 'Could not load feed',
        ru: 'Не удалось загрузить ленту',
        uz: 'Lentani yuklab bo‘lmadi',
      );
  String get feedEmptyFollowing => _t(
        en: 'Follow creators to see their public and private moments.',
        ru: 'Подпишитесь на авторов, чтобы видеть их публичные и приватные моменты.',
        uz: 'Mualliflarga obuna bo‘ling va ularning lahzalarini ko‘ring.',
      );
  String get feedEmptyDiscover => _t(
        en: 'No moments yet. Publish the first one!',
        ru: 'Пока нет моментов. Опубликуйте первый!',
        uz: 'Hozircha lahzalar yo‘q. Birinchisini joylang!',
      );
  String get exploreLoadFailed => _t(
        en: 'Could not load moments. Tap to retry.',
        ru: 'Не удалось загрузить моменты. Нажмите, чтобы повторить.',
        uz: 'Lahzalarni yuklab bo‘lmadi. Qayta urinish uchun bosing.',
      );
  String get exploreEmptyTitle => _t(
        en: 'No moments yet',
        ru: 'Пока нет моментов',
        uz: 'Hozircha lahzalar yo‘q',
      );
  String get exploreEmptySubtitle => _t(
        en: 'Publish your first moment — it will appear here.',
        ru: 'Опубликуйте первый момент — он появится здесь.',
        uz: 'Birinchi lahzangizni joylang — u shu yerda ko‘rinadi.',
      );

  // Chat & Share
  String get chatTitle => _t(en: 'Chat', ru: 'Чаты', uz: 'Chat');
  String get newMessageTitle => _t(
        en: 'New message',
        ru: 'Новое сообщение',
        uz: 'Yangi xabar',
      );
  String get searchPeopleHint => _t(
        en: 'Search people',
        ru: 'Поиск людей',
        uz: 'Odamlarni qidirish',
      );
  String get couldNotLoadChats => _t(
        en: 'Could not load chats. Tap to retry.',
        ru: 'Не удалось загрузить чаты. Нажмите, чтобы повторить.',
        uz: 'Chatlarni yuklab bo‘lmadi. Qayta urinish uchun bosing.',
      );
  String get couldNotLoadPeople => _t(
        en: 'Could not load people',
        ru: 'Не удалось загрузить пользователей',
        uz: 'Foydalanuvchilarni yuklab bo‘lmadi',
      );
  String get noPeopleFound => _t(
        en: 'No people found',
        ru: 'Пользователи не найдены',
        uz: 'Foydalanuvchilar topilmadi',
      );
  String get selectChatTitle => _t(
        en: 'Select a chat',
        ru: 'Выберите чат',
        uz: 'Suhbatni tanlang',
      );
  String get selectChatSubtitle => _t(
        en: 'Choose a conversation on the left or start a new message.',
        ru: 'Выберите диалог слева или начните новое сообщение.',
        uz: 'Chap tarafdan suhbatni tanlang yoki yangi xabar boshlang.',
      );
  String get deleteMessage => _t(
        en: 'Delete message',
        ru: 'Удалить сообщение',
        uz: 'Xabarni o‘chirish',
      );
  String get sendPhotoTitle => _t(
        en: 'Send photo',
        ru: 'Отправить фото',
        uz: 'Rasm yuborish',
      );

  // Notifications
  String get notificationsTitle => _t(
        en: 'Notifications',
        ru: 'Уведомления',
        uz: 'Bildirishnomalar',
      );
  String get noNotificationsYet => _t(
        en: 'No notifications yet',
        ru: 'Уведомлений пока нет',
        uz: 'Bildirishnomalar hozircha yo‘q',
      );
  String get notificationDeletedMoment => _t(
        en: 'This moment was deleted or not found.',
        ru: 'Этот момент был удалён или не найден.',
        uz: 'Bu moment o‘chirilgan yoki topilmadi.',
      );
  String get notificationOpenFailed => _t(
        en: 'Could not open this moment.',
        ru: 'Не удалось открыть этот момент.',
        uz: 'Momentni ochib bo‘lmadi.',
      );

  // Profile
  String get editProfileTitle => _t(
        en: 'Edit Profile',
        ru: 'Редактировать профиль',
        uz: 'Profilni tahrirlash',
      );
  String get displayNameLabel => _t(
        en: 'Display name',
        ru: 'Отображаемое имя',
        uz: 'Ko‘rinadigan ism',
      );
  String get displayNameHint => _t(
        en: 'Your name',
        ru: 'Ваше имя',
        uz: 'Ismingiz',
      );
  String get bioLabel => _t(
        en: 'Bio',
        ru: 'О себе',
        uz: 'Bio',
      );
  String get bioHint => _t(
        en: 'Setlog Creator',
        ru: 'Автор Setlog',
        uz: 'Setlog muallifi',
      );
  String get saveChanges => _t(
        en: 'Save changes',
        ru: 'Сохранить изменения',
        uz: 'O‘zgarishlarni saqlash',
      );
  String get profilePhotoTitle => _t(
        en: 'Profile photo',
        ru: 'Фото профиля',
        uz: 'Profil rasmi',
      );
  String get fromGallery => _t(
        en: 'From gallery',
        ru: 'Из галереи',
        uz: 'Galereyadan',
      );
  String get fromGallerySub => _t(
        en: 'Pick an existing photo',
        ru: 'Выбрать готовое фото',
        uz: 'Tayyor rasm tanlash',
      );
  String get fromCamera => _t(
        en: 'From camera',
        ru: 'Из камеры',
        uz: 'Kameradan',
      );
  String get fromCameraSub => _t(
        en: 'Take a new photo',
        ru: 'Сделать новое фото',
        uz: 'Yangi rasm olish',
      );
  String get changeCover => _t(
        en: 'Change cover',
        ru: 'Сменить обложку',
        uz: 'Muqovani almashtirish',
      );
  String get editMomentTitle => _t(
        en: 'Edit moment',
        ru: 'Редактировать момент',
        uz: 'Lahzani tahrirlash',
      );
  String get editMomentSub => _t(
        en: 'Photos, caption, music, hashtags and privacy',
        ru: 'Фото, описание, музыка, хештеги и приватность',
        uz: 'Rasmlar, tavsif, musiqa, heshteglar va maxfiylik',
      );
  String get deleteMomentTitle => _t(
        en: 'Delete moment',
        ru: 'Удалить момент',
        uz: 'Lahzani o‘chirish',
      );
  String get deleteMomentQuestion => _t(
        en: 'Delete moment?',
        ru: 'Удалить момент?',
        uz: 'Lahza o‘chirilsinmi?',
      );
  String get linkedAccountsTitle => _t(
        en: 'Linked Accounts',
        ru: 'Связанные аккаунты',
        uz: 'Ulangan hisoblar',
      );
  String get recentActivityTitle => _t(
        en: 'Recent Activity History',
        ru: 'История активности',
        uz: 'So‘nggi faoliyat tarixi',
      );

  // Attach sheet & Comments
  String get attachFileTitle => _t(
        en: 'Attach file',
        ru: 'Прикрепить файл',
        uz: 'Fayl biriktirish',
      );
  String get attachFileSub => _t(
        en: 'Choose upload source',
        ru: 'Выберите источник загрузки',
        uz: 'Yuklash manbasini tanlang',
      );
  String get openCameraTitle => _t(
        en: 'Open camera',
        ru: 'Открыть камеру',
        uz: 'Kamerani ochish',
      );
  String get openCameraSub => _t(
        en: 'Take a new photo',
        ru: 'Сделать новое фото',
        uz: 'Yangi rasm olish',
      );
  String get openGalleryTitle => _t(
        en: 'Open gallery',
        ru: 'Открыть галерею',
        uz: 'Galereyani ochish',
      );
  String get openGallerySub => _t(
        en: 'Pick a photo or video from albums',
        ru: 'Выбрать фото или видео из альбомов',
        uz: 'Albomdan rasm yoki video tanlash',
      );
  String get openFilesTitle => _t(
        en: 'Open files',
        ru: 'Открыть файлы',
        uz: 'Fayllarni ochish',
      );
  String get openFilesSub => _t(
        en: 'Documents, archives and other files',
        ru: 'Документы, архивы и другие файлы',
        uz: 'Hujjatlar, arxivlar va boshqa fayllar',
      );
  String get cancelReplyTooltip => _t(
        en: 'Cancel reply',
        ru: 'Отменить ответ',
        uz: 'Javobni bekor qilish',
      );

  // Share Moment
  String get shareMomentTitle => _t(
        en: 'Share Moment',
        ru: 'Новый момент',
        uz: 'Lahza ulashish',
      );
  String get editMomentScreenTitle => _t(
        en: 'Edit Moment',
        ru: 'Редактировать момент',
        uz: 'Lahzani tahrirlash',
      );
  String get captionAndTagsTitle => _t(
        en: 'Caption & tags',
        ru: 'Описание и теги',
        uz: 'Tavsif va teglar',
      );
  String get captionLabel => _t(
        en: 'Caption',
        ru: 'Описание',
        uz: 'Tavsif',
      );
  String get captionHint => _t(
        en: 'Write something about this moment...',
        ru: 'Расскажите об этом моменте...',
        uz: 'Bu lahza haqida yozing...',
      );
  String get captionHelper => _t(
        en: 'Add context for your followers',
        ru: 'Добавьте контекст для подписчиков',
        uz: 'Obunachilar uchun izoh qo‘shing',
      );
  String charsCount(int count) => _t(
        en: '$count chars',
        ru: '$count симв.',
        uz: '$count belgi',
      );
  String get audienceTitle => _t(
        en: 'Audience',
        ru: 'Аудитория',
        uz: 'Auditoriya',
      );
  String get everyone => _t(
        en: 'Everyone',
        ru: 'Все',
        uz: 'Hamma',
      );
  String get onlyFollowers => _t(
        en: 'Only followers',
        ru: 'Только подписчики',
        uz: 'Faqat obunachilar',
      );
  String get audiencePublic => _t(
        en: 'Public',
        ru: 'Публичный',
        uz: 'Ommaviy',
      );
  String get audiencePrivate => _t(
        en: 'Private',
        ru: 'Приватный',
        uz: 'Maxfiy',
      );
  String get watermarkPhotoTitle => _t(
        en: 'Watermarked photo',
        ru: 'Фото со штампом',
        uz: 'Belgili rasm',
      );
  String get watermarkPhotoSub => _t(
        en: 'Add date, device and text',
        ru: 'Добавить дату, устройство и текст',
        uz: 'Sana, qurilma va matn qo‘shish',
      );
  String get uploadsLabel => _t(
        en: 'Uploads',
        ru: 'Публикации',
        uz: 'Yuklamalar',
      );
  String get momentsTitle => _t(
        en: 'Moments',
        ru: 'Моменты',
        uz: 'Lahzalar',
      );
  String get momentSingle => _t(
        en: 'Moment',
        ru: 'Момент',
        uz: 'Lahza',
      );
  String get totalViewsLabel => _t(
        en: 'Total Views',
        ru: 'Просмотры',
        uz: 'Ko‘rishlar',
      );
  String get engagementLabel => _t(
        en: 'Engagement',
        ru: 'Вовлечённость',
        uz: 'Faollik',
      );
  String get addMusicStatus => _t(
        en: 'Add music to status',
        ru: 'Добавить музыку в статус',
        uz: 'Statusga musiqa qo‘shish',
      );
}

class AppLocaleScope extends InheritedWidget {
  const AppLocaleScope({
    super.key,
    required this.language,
    required super.child,
  });

  final AppLanguage language;

  @override
  bool updateShouldNotify(AppLocaleScope oldWidget) =>
      oldWidget.language != language;
}

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
