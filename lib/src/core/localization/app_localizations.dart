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

  // Auth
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
  String get autoSaveTitle => _t(
        en: 'Auto-Save to Camera Roll',
        ru: 'Автосохранение в галерею',
        uz: 'Galereyaga avtomatik saqlash',
      );
  String get autoSaveSub => _t(
        en: 'Save unedited captures to your device automatically',
        ru: 'Автоматически сохранять исходные фото и видео',
        uz: 'Tahrirlanmagan surat va videolarni avtomatik saqlash',
      );
  String get videoQualityTitle => _t(
        en: 'Video Quality',
        ru: 'Качество видео',
        uz: 'Video sifati',
      );
  String get videoQualitySub => _t(
        en: 'Default resolution for uploaded clips',
        ru: 'Разрешение по умолчанию для загружаемых клипов',
        uz: 'Yuklanadigan kliplar uchun standart sifat',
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
  String get signOut => _t(
        en: 'Sign Out',
        ru: 'Выйти',
        uz: 'Chiqish',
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
