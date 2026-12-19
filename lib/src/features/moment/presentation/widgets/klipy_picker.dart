import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/service/klipy_service.dart';
import 'package:share_moment/src/core/utils/z_layout.dart';
import 'package:share_moment/widgets/shimmer_box.dart';
import 'package:share_moment/widgets/zest_widgets.dart';

/// Открывает выбор GIF из KLIPY. Возвращает выбранную гифку или `null`.
Future<GifItem?> showKlipyPicker(BuildContext context) {
  return showModalBottomSheet<GifItem>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: ZLayout.sheetConstraints(context),
    builder: (_) => const _KlipyPickerSheet(),
  );
}

class _KlipyPickerSheet extends StatefulWidget {
  const _KlipyPickerSheet();

  @override
  State<_KlipyPickerSheet> createState() => _KlipyPickerSheetState();
}

class _KlipyPickerSheetState extends State<_KlipyPickerSheet> {
  final KlipyService _klipy = KlipyService();
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  int _requestGeneration = 0;
  List<GifItem> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load('');
  }

  @override
  void dispose() {
    _requestGeneration++;
    _debounce?.cancel();
    _search.dispose();
    _klipy.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () => _load(value));
  }

  Future<void> _load(String query) async {
    final generation = ++_requestGeneration;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = query.trim().isEmpty
          ? await _klipy.trending()
          : await _klipy.search(query);
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _error = e is KlipyApiException
            ? e.message
            : 'Не удалось подключиться к KLIPY. Проверьте интернет и доступ '
                  'к api.klipy.com.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: BoxDecoration(
        color: Z.bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Z.outline, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Z.line,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
              child: Row(
                children: [
                  Text('GIF', style: Z.display(20)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Z.tertiarySoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'KLIPY',
                      style: Z.text(
                        10,
                        w: FontWeight.w800,
                        color: Z.onTertiarySoft,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Z.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Z.outline, width: 1.6),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, size: 18, color: Z.ink2),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: _onQueryChanged,
                        textInputAction: TextInputAction.search,
                        style: Z.text(13.5, w: FontWeight.w600),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'Search KLIPY',
                          hintStyle: Z.text(13.5, color: Z.ink3),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const ZDash(),
            Flexible(child: _buildBody()),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Powered by KLIPY',
                style: Z.text(9.5, w: FontWeight.w700, color: Z.ink3),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        itemCount: 9,
        itemBuilder: (_, _) => const ShimmerBox(radius: 14),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        child: Column(
          children: [
            Text(
              'Не удалось загрузить GIF',
              style: Z.text(13.5, w: FontWeight.w700, color: Z.ink2),
            ),
            const SizedBox(height: 6),
            Text(_error!, style: Z.text(11.5, color: Z.ink3)),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _load(_search.text),
              child: Text(
                'Повторить',
                style: Z.text(13, w: FontWeight.w800, color: Z.primary),
              ),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Text(
          'Ничего не найдено',
          style: Z.text(13, w: FontWeight.w600, color: Z.ink3),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: _items.length,
      itemBuilder: (context, i) {
        final gif = _items[i];
        return _GifTile(gif: gif, onTap: () => Navigator.of(context).pop(gif));
      },
    );
  }
}

class _GifTile extends StatefulWidget {
  const _GifTile({required this.gif, required this.onTap});

  final GifItem gif;
  final VoidCallback onTap;

  @override
  State<_GifTile> createState() => _GifTileState();
}

class _GifTileState extends State<_GifTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: Z.line, width: 1.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: CachedNetworkImage(
              imageUrl: widget.gif.previewUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) => const ShimmerBox(radius: 0),
              errorWidget: (_, _, _) => ColoredBox(
                color: Z.surface2,
                child: Icon(Icons.gif_box_outlined, color: Z.ink3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
