import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:share_moment/src/core/utils/curse_words_check.dart';

enum ModerationCategory {
  safe,
  profanity,
  nsfw,
  violence,
  gore,
  hateSpeech,
  illegal,
  blockedBySafety,
  unknownError,
}

class ModerationResult {
  const ModerationResult({
    required this.allowed,
    required this.category,
    this.reason,
  });

  final bool allowed;
  final ModerationCategory category;
  final String? reason;

  const ModerationResult.safe()
    : allowed = true,
      category = ModerationCategory.safe,
      reason = null;
}

/// Одна картинка, отправляемая в Gemini на проверку.
///
/// Все картинки поста уходят в ОДНОМ запросе (несколько `InlineDataPart`),
/// чтобы не расходовать квоту и не увеличивать задержку.
class ModerationImage {
  const ModerationImage({required this.bytes, required this.mimeType});

  final Uint8List bytes;
  final String mimeType;
}

class ContentModerationService {
  ContentModerationService({GenerativeModel? model})
    : _model = model ?? _createDefaultModel();

  final GenerativeModel _model;

  static GenerativeModel _createDefaultModel() {
    return FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.5-flash-lite',
      safetySettings: [
        SafetySetting(HarmCategory.harassment, HarmBlockThreshold.low, null),
        SafetySetting(HarmCategory.hateSpeech, HarmBlockThreshold.low, null),
        SafetySetting(
          HarmCategory.sexuallyExplicit,
          HarmBlockThreshold.low,
          null,
        ),
        SafetySetting(
          HarmCategory.dangerousContent,
          HarmBlockThreshold.low,
          null,
        ),
      ],
      generationConfig: GenerationConfig(
        temperature: 0.1,
        responseMimeType: 'application/json',
        responseSchema: Schema.object(
          properties: {
            'allowed': Schema.boolean(
              description: 'Kontent Setlog qoidalariga mos bo‘lsa true, aks holda false.',
            ),
            'category': Schema.enumString(
              enumValues: [
                'safe',
                'profanity',
                'nsfw',
                'violence',
                'gore',
                'hateSpeech',
                'illegal',
              ],
            ),
            'reason': Schema.string(
              nullable: true,
              description: 'Agar allowed = false bo‘lsa o‘zbek tilida qisqa tushunarli sabab; ruxsat etilsa null.',
            ),
          },
        ),
      ),
    );
  }

  /// Moment joylash yoki tahrirlashdan oldin matn, teglar va barcha rasmlarni
  /// tekshiradi. Barcha rasmlar BITTA Gemini so‘rovida (bir nechta
  /// `InlineDataPart`) yuboriladi — bu kvota va kechikishni tejaydi.
  /// [failClosed] = true bo‘lsa, tarmoq/AI xatosida ham kontentni yuklamay to‘xtatadi.
  Future<ModerationResult> checkMoment({
    String? caption,
    List<String> tags = const [],
    List<ModerationImage> images = const [],
    bool failClosed = true,
  }) async {
    final textCombined = [
      if ((caption ?? '').trim().isNotEmpty) caption!.trim(),
      if (tags.isNotEmpty) tags.map((t) => '#$t').join(' '),
    ].join('\n');

    // 1. Tezkor mahalliy filtr (Gemini chaqirmasdan haqoratli so‘zlarni ushlaydi)
    if (textCombined.isNotEmpty && ProfanityFilter.hasBadWords(textCombined)) {
      return const ModerationResult(
        allowed: false,
        category: ModerationCategory.profanity,
        reason: 'Matn yoki teglarda haqoratli so‘zlar aniqlandi.',
      );
    }

    final validImages = images
        .where((img) => img.bytes.isNotEmpty)
        .toList(growable: false);
    final hasImage = validImages.isNotEmpty;
    if (textCombined.isEmpty && !hasImage) {
      return const ModerationResult.safe();
    }

    const systemPrompt = '''
Sen Setlog ijtimoiy tarmog‘ining qat'iy kontent moderatorisan.
Foydalanuvchi joylamoqchi bo‘lgan moment matni, teglari va BARCHA biriktirilgan rasmlarini sinchiklab tekshir.
Agar biriktirilgan rasmlardan BIRORTASI ham qoidalarga zid bo‘lsa, butun postni rad et (allowed = false).

Quyidagilardan birortasi aniqlansa allowed = false qil:
- nsfw: behayo, pornografik, yalang‘ochlik yoki 18+ sahnalar
- violence: zo‘ravonlik, kaltaklash, hujum, o‘ziga zarar yetkazish
- gore: qon, og‘ir jarohat, jasad, vahshiyona kadrlar
- hateSpeech: nafrat uyg‘otish, haqorat, tahdid, kamsitish
- illegal: qurol, giyohvand moddalar yoki noqonuniy faoliyat targ‘iboti

Ballar rasmlar 1 dan boshlab raqamlanadi. Xulosa qilishda qaysi rasm muammoli bo‘lganini hisobga ol.
Agar kontent oddiy, kundalik va xavfsiz bo‘lsa allowed = true, category = "safe", reason = null qaytar.
Agar allowed = false bo‘lsa, reason maydoniga foydalanuvchiga tushunarli qilib o‘zbek tilida 1 gaplik qisqa sabab yoz.
''';

    final parts = <Part>[
      TextPart(systemPrompt),
      TextPart(
        'Foydalanuvchi matni va teglari: ${textCombined.isEmpty ? "(yo‘q)" : textCombined}',
      ),
      if (hasImage)
        TextPart(
          'Quyida ${validImages.length} ta rasm yuborildi (1..${validImages.length}).',
        ),
      for (final img in validImages) InlineDataPart(img.mimeType, img.bytes),
    ];

    try {
      final response = await _model.generateContent([Content.multi(parts)]);

      // Gemini’ning ichki safety filtri bloklagan bo‘lsa
      if (response.promptFeedback?.blockReason != null) {
        return const ModerationResult(
          allowed: false,
          category: ModerationCategory.blockedBySafety,
          reason: 'Ushbu kontent xavfsizlik qoidalariga zid deb topildi.',
        );
      }

      final rawText = response.text?.trim();
      if (rawText == null || rawText.isEmpty) {
        return failClosed
            ? const ModerationResult(
                allowed: false,
                category: ModerationCategory.blockedBySafety,
                reason: 'Kontent xavfsizlik tekshiruvidan o‘ta olmadi.',
              )
            : const ModerationResult.safe();
      }

      final cleanJson = _stripCodeFences(rawText);
      final decoded = jsonDecode(cleanJson) as Map<String, dynamic>;
      final allowed = decoded['allowed'] as bool? ?? false;
      final rawCat = decoded['category'] as String? ?? 'safe';
      final reason = decoded['reason'] as String?;

      return ModerationResult(
        allowed: allowed,
        category: _mapCategory(rawCat, allowed),
        reason: allowed
            ? null
            : (reason?.trim().isNotEmpty == true
                  ? reason!.trim()
                  : 'Ushbu moment Setlog qoidalariga mos kelmaydi.'),
      );
    } catch (e, stackTrace) {
      debugPrint('AI MODERATION ERROR: $e');
      debugPrint('STACKTRACE: $stackTrace');

      final msg = e.toString().toLowerCase();
      if (msg.contains('safety') || msg.contains('blocked')) {
        return const ModerationResult(
          allowed: false,
          category: ModerationCategory.blockedBySafety,
          reason: 'Rasm yoki matn xavfsizlik qoidalariga zid deb topildi.',
        );
      }

      final isNetworkError =
          msg.contains('socket') ||
          msg.contains('network') ||
          msg.contains('failed host lookup') ||
          msg.contains('timeout');

      if (failClosed) {
        return ModerationResult(
          allowed: false,
          category: ModerationCategory.unknownError,
          reason: isNetworkError
              ? 'Internet aloqasini tekshirib qayta urining.'
              : 'AI tekshiruv xizmatida xatolik yuz berdi. Birozdan so‘ng qayta urining.',
        );
      }
      return const ModerationResult.safe();
    }
  }

  String _stripCodeFences(String text) {
    final trimmed = text.trim();
    if (!trimmed.startsWith('```')) return trimmed;
    return trimmed
        .replaceFirst(RegExp(r'^```(?:json)?\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();
  }

  ModerationCategory _mapCategory(String raw, bool allowed) {
    if (allowed) return ModerationCategory.safe;
    return switch (raw) {
      'profanity' => ModerationCategory.profanity,
      'nsfw' => ModerationCategory.nsfw,
      'violence' => ModerationCategory.violence,
      'gore' => ModerationCategory.gore,
      'hateSpeech' => ModerationCategory.hateSpeech,
      'illegal' => ModerationCategory.illegal,
      _ => ModerationCategory.blockedBySafety,
    };
  }
}
