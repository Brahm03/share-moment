import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_localizations.dart';
import 'package:share_moment/src/core/localization/language_picker.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/src/core/utils/zest_snackbar.dart';
import 'package:share_moment/src/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:share_moment/src/features/auth/presentation/widget/auth_divider.dart';
import 'package:share_moment/src/features/auth/presentation/widget/auth_header.dart';
import 'package:share_moment/src/features/auth/presentation/widget/social_auth_section.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submit() {
    final username = _usernameController.text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^@+'), '');
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm = _confirmPasswordController.text;

    final l10n = context.l10n;
    setState(() {
      _usernameError = !RegExp(r'^[a-z0-9._]{3,24}$').hasMatch(username)
          ? l10n.invalidUsernameError
          : null;
      _emailError = !email.contains('@') ? l10n.invalidEmailError : null;
      _passwordError =
          password.length < 6 ? l10n.shortPasswordError : null;
      _confirmError = password != confirm ? l10n.passwordMismatchError : null;
    });

    if (_usernameError != null ||
        _emailError != null ||
        _passwordError != null ||
        _confirmError != null) {
      return;
    }

    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(
          AuthSignUpWithEmailRequested(
            email: email,
            password: password,
            username: username,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          // AuthGate tagida Shell() ochilgan, ustidagi SignUp oynasini yopamiz
          Navigator.of(context).popUntil((route) => route.isFirst);
          return;
        }

        final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
        if (!isCurrent) return;

        if (state is AuthFailure) {
          if (state.message.toLowerCase().contains('username')) {
            setState(() => _usernameError = state.message);
          }
          ZSnackBar.error(context, state.message);
        }
      },
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        final l10n = context.l10n;

        const Widget header = AuthHeader(
          title: 'Welcome to Setlog',
          subtitle:
              'Share moments through photos and short videos with friends',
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
            textInputAction: TextInputAction.next,
            errorText: _passwordError,
          ),
          const SizedBox(height: 14),
          ZField(
            label: 'Confirm password',
            hint: '••••••••',
            icon: Icons.lock_outline,
            trailing: _obscureConfirm
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            onTrailingTap: () =>
                setState(() => _obscureConfirm = !_obscureConfirm),
            obscure: _obscureConfirm,
            controller: _confirmPasswordController,
            textInputAction: TextInputAction.done,
            errorText: _confirmError,
          ),
          const SizedBox(height: 18),
          ZButton(
            label: 'Create account',
            trailingIcon: Icons.arrow_forward,
            tone: ZTone.primary,
            onTap: isLoading ? null : _submit,
          ),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: isLoading ? null : () => Navigator.of(context).pop(),
            child: Center(
              child: Text(
                'Already have an account? Sign in',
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
                      title: l10n.createAccount,
                      subtitle: l10n.signUpSubtitle,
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
                      label: l10n.usernameLabel,
                      hint: 'your_username',
                      icon: Icons.alternate_email,
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      errorText: _usernameError,
                    ),
                    const SizedBox(height: 14),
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
                      textInputAction: TextInputAction.next,
                      errorText: _passwordError,
                    ),
                    const SizedBox(height: 14),
                    ZField(
                      label: l10n.confirmPasswordLabel,
                      hint: '••••••••',
                      icon: Icons.lock_outline,
                      trailing: _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      onTrailingTap: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                      obscure: _obscureConfirm,
                      controller: _confirmPasswordController,
                      textInputAction: TextInputAction.done,
                      errorText: _confirmError,
                    ),
                    const SizedBox(height: 18),
                    ZButton(
                      label: l10n.createAccount,
                      trailingIcon: Icons.arrow_forward,
                      tone: ZTone.primary,
                      onTap: isLoading ? null : _submit,
                    ),
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: isLoading ? null : () => Navigator.of(context).pop(),
                      child: Center(
                        child: Text(
                          '${l10n.haveAccountPrompt} ${l10n.signInButton}',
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