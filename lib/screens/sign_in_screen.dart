import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

import 'package:share_moment/src/core/consts/theme/zest.dart';

import '../widgets/zest_widgets.dart';
import '../src/features/main/presentation/screens/shell.dart';

class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  void _enter(BuildContext context) {
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => const Shell()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
          children: [
            // Hero with decorative shapes
            SizedBox(
              height: 230,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned(
                    left: 6,
                    top: 14,
                    child: Icon(
                      Icons.star_rounded,
                      size: 46,
                      color: Z.secondary,
                    ),
                  ),
                  Positioned(
                    right: 26,
                    top: 18,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: Z.tertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const Positioned(
                    right: 70,
                    top: 78,
                    child: Icon(Icons.auto_awesome, size: 22, color: Z.primary),
                  ),
                  Positioned(
                    top: 26,
                    child: Transform.rotate(
                      angle: -0.12,
                      child: const ZMark(size: 76),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Column(
                      children: [
                        Text(
                          'Welcome to Setlog',
                          textAlign: TextAlign.center,
                          style: Z.display(32),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Share moments through photos and short videos with friends',
                          textAlign: TextAlign.center,
                          style: Z.text(
                            13.5,
                            w: FontWeight.w600,
                            color: Z.ink2,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const ZButton(label: 'Continue with Google', icon: Icons.public),
            const SizedBox(height: 12),
            const ZButton(label: 'Continue with Apple', icon: Icons.smartphone),
            const SizedBox(height: 12),
            const ZButton(label: 'Continue with GitHub', icon: Icons.code),
            const SizedBox(height: 18),
            // "or" divider
            Row(
              children: [
                const Expanded(child: ZDash()),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Z.secondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Z.ink, width: 1.5),
                  ),
                  child: Text(
                    'or',
                    style: Z.text(11, w: FontWeight.w800, color: Z.onSecondary),
                  ),
                ),
                const Expanded(child: ZDash()),
              ],
            ),
            const SizedBox(height: 18),
            const ZField(
              label: 'Email address',
              hint: 'name@example.com',
              icon: Icons.mail_outline,
            ),
            const SizedBox(height: 14),
            const ZField(
              label: 'Password',
              hint: '••••••••',
              icon: Icons.lock_outline,
              trailing: Icons.visibility_outlined,
              obscure: true,
            ),
            const SizedBox(height: 14),
            const ZField(
              label: 'Confirm password',
              hint: '••••••••',
              icon: Icons.lock_outline,
              obscure: true,
            ),
            const SizedBox(height: 18),
            ZButton(
              label: 'Create account',
              trailingIcon: Icons.arrow_forward,
              tone: ZTone.primary,
              onTap: () => _enter(context),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: () => _enter(context),
              child: Center(
                child: Text(
                  'Already have an account? Sign in',
                  style: Z.text(12.5, w: FontWeight.w700, color: Z.ink2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
