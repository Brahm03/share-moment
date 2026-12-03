import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

typedef LinkedProviderInfo = ({
  String label,
  String subtitle,
  IconData icon,
  int tone,
});

extension AuthUserX on User? {
  String get displayNameOrFallback {
    final name = this?.displayName?.trim();
    if (name != null && name.isNotEmpty) return name;

    final email = this?.email?.trim();
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }
    return 'Setlog User';
  }

  String get handle {
    final base = (this?.email?.split('@').first ?? displayNameOrFallback)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9._]'), '');
    return '@${base.isEmpty ? 'setlog' : base}';
  }

  List<LinkedProviderInfo> get linkedProviders {
    final user = this;
    if (user == null) return const [];

    return user.providerData.map((info) {
      final detail = info.email ?? info.displayName ?? 'Connected';
      return switch (info.providerId) {
        'google.com' => (
            label: 'Google',
            subtitle: 'Google ($detail)',
            icon: Icons.public,
            tone: 0,
          ),
        'facebook.com' => (
            label: 'Facebook',
            subtitle: 'Facebook ($detail)',
            icon: Icons.facebook,
            tone: 2,
          ),
        'password' => (
            label: 'Email',
            subtitle: 'Email ($detail)',
            icon: Icons.mail_outline,
            tone: 1,
          ),
        _ => (
            label: info.providerId,
            subtitle: '${info.providerId} ($detail)',
            icon: Icons.link,
            tone: 1,
          ),
      };
    }).toList();
  }

  String get connectedSummary {
    final labels = linkedProviders.map((p) => p.label).toSet();
    return labels.isEmpty ? 'None' : labels.join(', ');
  }
}