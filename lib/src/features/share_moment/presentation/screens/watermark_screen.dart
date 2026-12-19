import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/watermark_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';

import '../../../../../widgets/zest_widgets.dart';
import '../bloc/watermark_bloc.dart';

/// Example screen: take/pick a photo and bake a stamp (date, device, custom
/// text) into the resulting image file.
class WatermarkScreen extends StatelessWidget {
  const WatermarkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WatermarkBloc()..add(const WatermarkStarted()),
      child: const _WatermarkView(),
    );
  }
}

class _WatermarkView extends StatefulWidget {
  const _WatermarkView();

  @override
  State<_WatermarkView> createState() => _WatermarkViewState();
}

class _WatermarkViewState extends State<_WatermarkView> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _customCtrl = TextEditingController();

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _customCtrl.addListener(
      () => context.read<WatermarkBloc>().add(
            WatermarkCustomTextChanged(_customCtrl.text),
          ),
    );
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  // ---- Picking & permissions ---------------------------------------------

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;

    if (source == ImageSource.camera) {
      if (!await _ensurePermission(Permission.camera, 'камере')) return;
    } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // На Android/Web системный выборщик картинок разрешений не требует.
      if (!await _ensurePermission(Permission.photos, 'галерее')) return;
    }

    setState(() => _busy = true);
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 92,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      context.read<WatermarkBloc>().add(WatermarkSourceSelected(bytes));
    } catch (e) {
      _snack('Не удалось получить изображение: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _ensurePermission(Permission permission, String label) async {
    if (kIsWeb) return true;

    var status = await permission.status;
    if (status.isGranted || status.isLimited) return true;

    if (status.isPermanentlyDenied) {
      await _openSettings(label);
      return false;
    }

    status = await permission.request();
    if (status.isGranted || status.isLimited) return true;

    if (status.isPermanentlyDenied) {
      await _openSettings(label);
    } else {
      _snack('Доступ к $label не предоставлен');
    }
    return false;
  }

  Future<void> _openSettings(String label) async {
    if (!mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Z.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Z.outline, width: 2),
        ),
        title: Text(
          'Нужен доступ к $label',
          style: Z.text(16, w: FontWeight.w800),
        ),
        content: Text(
          'Разрешите доступ в настройках приложения, чтобы продолжить.',
          style: Z.text(13.5, color: Z.ink2, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Отмена',
              style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Настройки',
              style: Z.text(13.5, w: FontWeight.w800, color: Z.primary),
            ),
          ),
        ],
      ),
    );
    if (open == true) await openAppSettings();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Z.inverse,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Text(
            message,
            style: Z.text(13, w: FontWeight.w600, color: Z.onInverse),
          ),
        ),
      );
  }

  // ---- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Z.canvas,
      body: BlocBuilder<WatermarkBloc, WatermarkState>(
        builder: (context, state) {
          final canGenerate = state.hasSource && !state.isProcessing;
          // Планшет и двухэкранные устройства: слева превью, справа настройки.
          final bool twoPane =
              ZLayout.widthOf(context) >= 720 || ZLayout.hasHinge(context);

          final Column previewSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Preview + Camera / Gallery card
              _previewCard(state),
              if (state.hasResult) ...[
                const SizedBox(height: 12),
                _resultInfo(state.result!.length),
              ],
              if (state.error != null) ...[
                const SizedBox(height: 12),
                _errorInfo(state.error!),
              ],
            ],
          );

          final Column formSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              // 2. Text & Stamp settings card
              _settingsCard(state),
              const SizedBox(height: 20),
              // 3. Primary CTA
              IgnorePointer(
                ignoring: !canGenerate,
                child: Opacity(
                  opacity: canGenerate ? 1 : 0.55,
                  child: ZButton(
                    label: state.isProcessing ? 'Обработка…' : 'Нанести штамп',
                    icon: Icons.auto_fix_high_outlined,
                    tone: ZTone.primary,
                    onTap: canGenerate
                        ? () => context.read<WatermarkBloc>().add(
                            const WatermarkGenerationRequested(),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          );

          final header = const ZHeader(
            title: 'Фото со штампом',
            showBack: true,
          );

          if (twoPane) {
            return ZTwoPane(
              tabletStartWidth: 420,
              startPane: ZPage(
                children: [
                  header,
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: previewSection,
                  ),
                  SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
                ],
              ),
              endPane: ZPage(
                children: [
                  SizedBox(height: MediaQuery.paddingOf(context).top + 14),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: formSection,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          }

          return ZPage(
            children: [
              header,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [...previewSection.children, formSection],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _previewCard(WatermarkState state) {
    return ZBlock(
      radius: 26,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SizedBox(
            height: 300,
            width: double.infinity,
            child: state.hasSource
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(color: Z.outline),
                      Image.memory(
                        state.result ?? state.source!,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            size: 34,
                            color: Z.artInk,
                          ),
                        ),
                      ),
                      if (!state.hasResult) _overlay(state),
                      if (state.isProcessing)
                        Container(
                          color: Z.outline.withValues(alpha: 0.35),
                          alignment: Alignment.center,
                          child: CircularProgressIndicator(
                            color: Z.primary,
                          ),
                        ),
                    ],
                  )
                : _emptyPreview(),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Z.surface,
              border: Border(top: BorderSide(color: Z.outline, width: 2)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: IgnorePointer(
                    ignoring: _busy,
                    child: ZButton(
                      label: 'Камера',
                      icon: Icons.photo_camera_outlined,
                      tone: ZTone.soft,
                      small: true,
                      onTap: _busy ? null : () => _pick(ImageSource.camera),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IgnorePointer(
                    ignoring: _busy,
                    child: ZButton(
                      label: 'Галерея',
                      icon: Icons.photo_library_outlined,
                      tone: ZTone.plain,
                      small: true,
                      onTap: _busy ? null : () => _pick(ImageSource.gallery),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyPreview() {
    return Container(
      color: Z.surface2,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ZIconTile(
              icon: Icons.add_a_photo_outlined,
              tone: ZTone.soft,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'Сделайте фото или выберите изображение',
              textAlign: TextAlign.center,
              style: Z.text(13.5, w: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Дата, модель устройства и текст «впечатаются» в файл',
              textAlign: TextAlign.center,
              style: Z.text(12, color: Z.ink2),
            ),
          ],
        ),
      ),
    );
  }

  /// Слой-превью штампа поверх исходного изображения (до генерации).
  Widget _overlay(WatermarkState state) {
    final lines = _visibleLines(state);
    if (lines.isEmpty) return const SizedBox.shrink();

    final alignment = switch (state.style.position) {
      WatermarkPosition.topLeft => Alignment.topLeft,
      WatermarkPosition.topRight => Alignment.topRight,
      WatermarkPosition.bottomLeft => Alignment.bottomLeft,
      WatermarkPosition.bottomRight => Alignment.bottomRight,
    };

    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: state.style.badgeColor
                .withValues(alpha: state.style.badgeOpacity),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final line in lines)
                Text(
                  line,
                  style: Z.text(
                    11,
                    w: FontWeight.w600,
                    color: state.style.textColor,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _settingsCard(WatermarkState state) {
    final style = state.style;
    return ZBlock(
      radius: 26,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ZField(
            label: 'Свой текст',
            hint: 'Например: Съёмка на натуре, Москва',
            icon: Icons.edit_outlined,
            controller: _customCtrl,
            maxLines: 2,
            helper: 'Оставьте пустым — строка не появится в штампе',
          ),
          const SizedBox(height: 16),
          const ZDash(),
          const SizedBox(height: 14),
          Text('Положение', style: Z.text(12.5, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              _positionChip(style, WatermarkPosition.topLeft, Icons.north_west),
              const SizedBox(width: 8),
              _positionChip(
                  style, WatermarkPosition.topRight, Icons.north_east),
              const SizedBox(width: 8),
              _positionChip(
                  style, WatermarkPosition.bottomLeft, Icons.south_west),
              const SizedBox(width: 8),
              _positionChip(
                  style, WatermarkPosition.bottomRight, Icons.south_east),
            ],
          ),
          const SizedBox(height: 16),
          Text('Цвет текста', style: Z.text(12.5, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              _swatch(style, const Color(0xFFFFFFFF)),
              const SizedBox(width: 10),
              _swatch(style, const Color(0xFF111111)),
              const SizedBox(width: 10),
              _swatch(style, Z.primary),
              const SizedBox(width: 10),
              _swatch(style, Z.secondary),
            ],
          ),
          const SizedBox(height: 16),
          const ZDash(),
          const SizedBox(height: 14),
          _slider(
            label: 'Размер шрифта',
            value: style.fontSize,
            min: 10,
            max: 34,
            display: '${style.fontSize.round()} px',
            onChanged: (v) => _updateStyle(style.copyWith(fontSize: v)),
          ),
          const SizedBox(height: 6),
          _slider(
            label: 'Прозрачность плашки',
            value: style.badgeOpacity,
            min: 0,
            max: 1,
            display: '${(style.badgeOpacity * 100).round()}%',
            onChanged: (v) => _updateStyle(style.copyWith(badgeOpacity: v)),
          ),
          const SizedBox(height: 10),
          const ZDash(),
          const SizedBox(height: 6),
          _toggle(
            icon: Icons.schedule_rounded,
            tone: ZTone.primary,
            label: 'Дата и время',
            value: style.showDateTime,
            onChanged: (v) => _updateStyle(style.copyWith(showDateTime: v)),
          ),
          const ZDash(),
          _toggle(
            icon: Icons.smartphone_rounded,
            tone: ZTone.secondary,
            label: 'Модель устройства',
            value: style.showDevice,
            onChanged: (v) => _updateStyle(style.copyWith(showDevice: v)),
          ),
          const ZDash(),
          _toggle(
            icon: Icons.short_text_rounded,
            tone: ZTone.tertiary,
            label: 'Свой текст',
            value: style.showCustomText,
            onChanged: (v) => _updateStyle(style.copyWith(showCustomText: v)),
          ),
        ],
      ),
    );
  }

  Widget _positionChip(
    WatermarkStyle style,
    WatermarkPosition position,
    IconData icon,
  ) {
    final selected = style.position == position;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _updateStyle(style.copyWith(position: position)),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 44,
          decoration: BoxDecoration(
            color: selected ? Z.primary : Z.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? Z.outline : Z.line,
              width: selected ? 2 : 1.5,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Z.outline,
                      offset: Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            icon,
            size: 19,
            color: selected ? Z.onPrimary : Z.ink2,
          ),
        ),
      ),
    );
  }

  Widget _swatch(WatermarkStyle style, Color color) {
    final selected = style.textColor.toARGB32() == color.toARGB32();
    final checkColor = color.computeLuminance() > 0.5 ? Z.ink : Z.onPrimary;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _updateStyle(style.copyWith(textColor: color)),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Z.outline, width: 2),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Z.outline,
                    offset: Offset(0, 2),
                    blurRadius: 0,
                  ),
                ]
              : null,
        ),
        child: selected ? Icon(Icons.check_rounded, size: 17, color: checkColor) : null,
      ),
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String display,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Z.text(12.5, w: FontWeight.w800)),
            ),
            ZBadge(
              display,
              fill: Z.primarySoft,
              color: Z.onPrimarySoft,
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: Z.primary,
            inactiveTrackColor: Z.primarySoft,
            thumbColor: Z.surface,
            overlayColor: Z.primary.withValues(alpha: 0.12),
            trackHeight: 6,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _toggle({
    required IconData icon,
    required ZTone tone,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          ZIconTile(icon: icon, tone: tone, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: Z.text(13.5, w: FontWeight.w700)),
          ),
          ZSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _resultInfo(int bytes) {
    return ZBlock(
      radius: 20,
      lip: 2,
      fill: Z.tertiarySoft,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 20,
            color: Z.onTertiarySoft,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Штамп «впечатан» в файл · ${_formatSize(bytes)} PNG',
              style: Z.text(12.5, w: FontWeight.w700, color: Z.onTertiarySoft),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorInfo(String error) {
    return ZBlock(
      radius: 20,
      lip: 2,
      fill: Z.secondarySoft,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 20, color: Z.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: Z.text(12.5, w: FontWeight.w700, color: Z.danger),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _visibleLines(WatermarkState state) {
    return <String>[
      if (state.style.showDateTime) state.dateTimeText,
      if (state.style.showDevice) state.deviceText,
      if (state.style.showCustomText) state.customText,
    ].map((line) => line.trim()).where((line) => line.isNotEmpty).toList();
  }

  void _updateStyle(WatermarkStyle style) =>
      context.read<WatermarkBloc>().add(WatermarkStyleChanged(style));

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes Б';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} КБ';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} МБ';
  }
}