import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/localization/language_picker.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:share_moment/src/features/auth/presentation/widget/auth_divider.dart';
import 'package:share_moment/src/features/auth/presentation/widget/auth_header.dart';
import 'package:share_moment/src/features/auth/presentation/widget/social_auth_section.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final l10n = context.l10n;
    setState(() {
      _emailError = !email.contains('@') ? l10n.invalidEmailError : null;
      _passwordError =
          password.length < 6 ? l10n.shortPasswordError : null;
    });

    if (_emailError != null || _passwordError != null) return;

    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
          AuthSignInWithEmailRequested(email: email, password: password),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
        if (!isCurrent) return;

        if (state is AuthFailure) {
          ZSnackBar.error(context, state.message);
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        final l10n = context.l10n;

        const Widget header = AuthHeader(
          title: 'Welcome back',
          subtitle: 'Sign in to continue sharing moments with friends',
        );

        final List<Widget> formChildren = <Widget>[
          SocialAuthSection(
            onGoogleTap: isLoading
                ? null
                : () => context
                    .read<AuthBloc>()
                    .add(const AuthSignInWithGoogleRequested()),
            onFacebookTap: isLoading
                ? null
                : () => context
                    .read<AuthBloc>()
                    .add(const AuthSignInWithFacebookRequested()),
          ),
          const SizedBox(height: 18),
          const AuthDivider(),
          const SizedBox(height: 18),
          ZField(
            label: 'Email address',
            hint: 'name@example.com',
            icon: Icons.mail_outline,
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            errorText: _emailError,
          ),
          const SizedBox(height: 14),
          ZField(
            label: 'Password',
            hint: '••••••••',
            icon: Icons.lock_outline,
            trailing: _obscurePassword
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            onTrailingTap: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            obscure: _obscurePassword,
            controller: _passwordController,
            textInputAction: TextInputAction.done,
            errorText: _passwordError,
          ),
          const SizedBox(height: 18),
          ZButton(
            label: 'Sign in',
            trailingIcon: Icons.arrow_forward,
            tone: ZTone.primary,
            onTap: isLoading ? null : _submit,
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: isLoading
                ? null
                : () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const SignUpScreen(),
                      ),
                    );
                  },
            child: Center(
              child: Text(
                "Don't have an account? Sign up",
                style: Z.text(12.5, w: FontWeight.w700, color: Z.ink2),
              ),
            ),
          ),
        ];

        // Двухэкранный режим: бренд-шапка слева, форма — справа, чтобы ни один
        // элемент не пересекал физический шов. Планшет без петли — форма в
        // аккуратной центрированной колонке. Телефон — раскладка без изменений.
        final Widget content;
        if (ZLayout.hasHinge(context)) {
          content = ZTwoPane(
            tabletStartWidth: 360,
            startPane: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: header,
              ),
            ),
            endPane: ListView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              children: formChildren,
            ),
          );
        } else {
          content = ZLayout.centeredConstrained(
            context,
            ListView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
              children: <Widget>[
                header,
                const SizedBox(height: 18),
                ...formChildren,
              ],
            ),
            460,
          );
        }

        return Scaffold(
          backgroundColor: Z.canvas,
          body: Stack(
            children: [
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
                  children: [
                    const SizedBox(height: 8),
                    const AuthLanguageButton(),
                    AuthHeader(
                      title: l10n.welcomeBack,
                      subtitle: l10n.signInSubtitle,
                    ),
                    const SizedBox(height: 18),
                    SocialAuthSection(
                      onGoogleTap: isLoading
                          ? null
                          : () => context
                              .read<AuthBloc>()
                              .add(const AuthSignInWithGoogleRequested()),
                      onFacebookTap: isLoading
                          ? null
                          : () => context
                              .read<AuthBloc>()
                              .add(const AuthSignInWithFacebookRequested()),
                    ),
                    const SizedBox(height: 18),
                    const AuthDivider(),
                    const SizedBox(height: 18),
                    ZField(
                      label: l10n.emailLabel,
                      hint: 'name@example.com',
                      icon: Icons.mail_outline,
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      errorText: _emailError,
                    ),
                    const SizedBox(height: 14),
                    ZField(
                      label: l10n.passwordLabel,
                      hint: '••••••••',
                      icon: Icons.lock_outline,
                      trailing: _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      onTrailingTap: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      obscure: _obscurePassword,
                      controller: _passwordController,
                      textInputAction: TextInputAction.done,
                      errorText: _passwordError,
                    ),
                    const SizedBox(height: 18),
                    ZButton(
                      label: l10n.signInButton,
                      trailingIcon: Icons.arrow_forward,
                      tone: ZTone.primary,
                      onTap: isLoading ? null : _submit,
                    ),
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: isLoading
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SignUpScreen(),
                                ),
                              );
                            },
                      child: Center(
                        child: Text(
                          '${l10n.noAccountPrompt} ${l10n.signUpButton}',
                          style: Z.text(12.5, w: FontWeight.w700, color: Z.ink2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isLoading)
                Container(
                  color: Colors.black26,
                  child: const Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        );
      },
    );
  }
}