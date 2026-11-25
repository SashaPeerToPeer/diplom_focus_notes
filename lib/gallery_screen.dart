import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ПОКА НЕ ИСПОЛЬЗУЕТСЯ — НЕ ПОДКЛЮЧАТЬ.
///
/// Заглушка «Фото»: серые квадраты вместо снимков. Решение автора
/// (25.11.2026): тап по иконке и виджету «Фото» ничего не открывает,
/// потому что ненастоящая галерея выдала бы имитацию, если зритель
/// случайно в неё попадёт. Вернуться к экрану, когда галерея будет
/// настоящей (например, с загрузкой фото в настройках).
///
/// Известная проблема: нижняя панель («Годы / Месяцы / Все» с двумя
/// кругами) шире узких экранов (≈ 360 pt и уже).
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _jumpedToBottom = false;

  // 0 = внизу, 1 = скроллнули вверх
  final ValueNotifier<double> _bottomT = ValueNotifier<double>(0);

  // Заглушки фото/видео
  late final List<_GalleryItem> items = List.generate(320, (i) {
    final r = math.Random(i * 9973);
    final isVideo = r.nextDouble() < 0.22;
    final dur = Duration(seconds: 3 + r.nextInt(70));
    return _GalleryItem(
      id: i,
      isVideo: isVideo,
      duration: dur,
      seed: i * 131 + 7,
    );
  });

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_handleScrollForBottomBar);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpToBottom();
      _handleScrollForBottomBar();
    });
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_handleScrollForBottomBar);
    _scrollCtrl.dispose();
    _bottomT.dispose();
    super.dispose();
  }

  void _jumpToBottom() {
    if (_jumpedToBottom) return;
    _jumpedToBottom = true;
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
  }

  void _handleScrollForBottomBar() {
    if (!_scrollCtrl.hasClients) return;

    final pos = _scrollCtrl.position;
    final distToBottom = (pos.maxScrollExtent - pos.pixels).clamp(0.0, 999999.0);

    // ✅ "Щелчок" как в рефе
    const double thresholdPx = 60.0;
    final next = distToBottom > thresholdPx ? 1.0 : 0.0;

    if (_bottomT.value != next) _bottomT.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final topSafe = MediaQuery.of(context).padding.top;
    final bottomSafe = MediaQuery.of(context).padding.bottom;

    // ✅ Твои цифры:
    // - 10px от последней картинки до верхней точки овала
    // - 40px от нижней точки овала до низа экрана (+safe)
    const gapFromGridToOval = 10.0;
    const ovalToBottom = 40.0;
    const circleSize = 46.0;

    final bottomTail = circleSize + ovalToBottom + gapFromGridToOval + bottomSafe;

    return CupertinoTheme(
      data: const CupertinoThemeData(brightness: Brightness.light),
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.white,
        child: Stack(
          children: [
            CustomScrollView(
              controller: _scrollCtrl,
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _IOSPhotosHeaderDelegateSoft(
                    topSafe: topSafe,
                    title: 'Медиатека',
                    dateText: '8—24 июля 2022 г.',
                    onSearch: () => HapticFeedback.selectionClick(),
                    onSelect: () => HapticFeedback.selectionClick(),
                    onAvatar: () => HapticFeedback.selectionClick(),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 2)),

                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 2,
                      crossAxisSpacing: 2,
                      childAspectRatio: 1,
                    ),
                    delegate: SliverChildBuilderDelegate(
                          (context, index) {
                        final it = items[index];
                        return _ThumbTile(item: it, onTap: () => HapticFeedback.selectionClick());
                      },
                      childCount: items.length,
                    ),
                  ),
                ),

                // хвост под панель
                SliverToBoxAdapter(child: SizedBox(height: bottomTail)),
              ],
            ),

            _BottomBar(t: _bottomT),
          ],
        ),
      ),
    );
  }
}

/// ─────────────────────────────────────────────
/// TOP HEADER (как было)
/// ─────────────────────────────────────────────
class _IOSPhotosHeaderDelegateSoft extends SliverPersistentHeaderDelegate {
  final double topSafe;
  final String title;
  final String dateText;
  final VoidCallback onSearch;
  final VoidCallback onSelect;
  final VoidCallback onAvatar;

  _IOSPhotosHeaderDelegateSoft({
    required this.topSafe,
    required this.title,
    required this.dateText,
    required this.onSearch,
    required this.onSelect,
    required this.onAvatar,
  });

  @override
  double get minExtent => topSafe + 96;

  @override
  double get maxExtent => topSafe + 96;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 0.9, sigmaY: 0.9),
            child: const SizedBox.expand(),
          ),
          IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.22, 0.70, 1.0],
                  colors: [
                    Color(0xA8000000),
                    Color(0x72000000),
                    Color(0x22000000),
                    Color(0x00000000),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: topSafe),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: CupertinoColors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.6,
                            height: 1.0,
                          ),
                        ),
                      ),
                      _HeaderTrailing(onSearch: onSearch, onSelect: onSelect, onAvatar: onAvatar),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    dateText,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Color(0xE6FFFFFF),
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _IOSPhotosHeaderDelegateSoft oldDelegate) {
    return oldDelegate.topSafe != topSafe ||
        oldDelegate.title != title ||
        oldDelegate.dateText != dateText;
  }
}

class _HeaderTrailing extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onSelect;
  final VoidCallback onAvatar;

  const _HeaderTrailing({
    required this.onSearch,
    required this.onSelect,
    required this.onAvatar,
  });

  @override
  Widget build(BuildContext context) {
    const grayMaterial = Color(0x66FFFFFF);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 0,
          onPressed: onSearch,
          child: const _CircleIcon(
            bg: CupertinoColors.activeBlue,
            child: Icon(CupertinoIcons.search, color: CupertinoColors.white, size: 20),
          ),
        ),
        const SizedBox(width: 10),
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          borderRadius: BorderRadius.circular(18),
          color: grayMaterial,
          onPressed: onSelect,
          child: const Text(
            'Выбрать',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: CupertinoColors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onAvatar,
          child: const _CircleIcon(
            bg: grayMaterial,
            child: Center(
              child: Text(
                'Я',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: CupertinoColors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CircleIcon extends StatelessWidget {
  final Color bg;
  final Widget child;

  const _CircleIcon({required this.bg, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: child,
    );
  }
}

/// ─────────────────────────────────────────────
/// Tinted glass: blur + tint базового цвета панели + затемнение
/// ─────────────────────────────────────────────
class _TintedGlass extends StatelessWidget {
  final double radius;
  final Widget child;
  final bool enabled;
  final double blur;

  /// цвет “как панель”
  final Color baseTint;

  /// доп. затемнение при скролле вверх (0..255)
  final int darkenAlpha;

  const _TintedGlass({
    required this.radius,
    required this.child,
    required this.enabled,
    required this.baseTint,
    this.darkenAlpha = 0,
    this.blur = 22,
  });

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: child,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            // ✅ tint “как панель”
            ColoredBox(color: baseTint),

            // ✅ затемнение при скролле вверх
            if (darkenAlpha > 0) ColoredBox(color: const Color(0xFF000000).withAlpha(darkenAlpha)),

            // ✅ микроблик сверху
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFFFFFFFF).withAlpha(10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),

            // ✅ контент
            child,
          ],
        ),
      ),
    );
  }
}

/// ─────────────────────────────────────────────
/// BOTTOM BAR
/// LIGHT: обычная панель
/// DARK: тот же цвет панели, но с материалом (tinted glass) + белый текст
/// ─────────────────────────────────────────────
class _BottomBar extends StatefulWidget {
  final ValueNotifier<double> t; // 0 или 1
  const _BottomBar({required this.t});

  @override
  State<_BottomBar> createState() => _BottomBarState();
}

class _BottomBarState extends State<_BottomBar> {
  int _tab = 2;

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.of(context).padding.bottom;
    const ovalToBottom = 40.0;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: AnimatedBuilder(
        animation: widget.t,
        builder: (context, _) {
          final dark = widget.t.value == 1.0;

          // LIGHT (как у тебя "правильно" внизу)
          const segBg = Color(0xFFE6E6E8);
          const selBg = Color(0xFF8F8F94);
          final unSelTextLight = CupertinoColors.black.withOpacity(0.55);
          const selTextLight = CupertinoColors.white;
          const circleBg = Color(0xFFE6E6E8);
          final circleIconLight = CupertinoColors.black.withOpacity(0.60);

          // DARK material: белые иконки/текст + tinted glass
          const textDark = CupertinoColors.white;
          const int darkenAlpha = 70; // ✅ делай темнее/светлее (40..90)

          final showDim = dark;

          Widget leftCircle;
          Widget segment;
          Widget rightCircle;

          if (!dark) {
            // LIGHT: без материала
            leftCircle = _CircleButton(
              bg: circleBg,
              icon: CupertinoIcons.arrow_up_arrow_down,
              iconColor: circleIconLight,
              onTap: () => HapticFeedback.selectionClick(),
            );

            segment = _SegmentControl(
              bg: segBg,
              selectedBg: selBg,
              selectedText: selTextLight,
              unselectedText: unSelTextLight,
              tab: _tab,
              onSelect: (i) {
                HapticFeedback.selectionClick();
                setState(() => _tab = i);
              },
            );

            rightCircle = _CircleButton(
              bg: circleBg,
              icon: CupertinoIcons.xmark,
              iconColor: circleIconLight,
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).maybePop();
              },
            );
          } else {
            // DARK: tinted glass на каждом элементе
            leftCircle = _TintedGlass(
              radius: 999,
              enabled: true,
              baseTint: circleBg,
              darkenAlpha: darkenAlpha,
              child: _CircleButton(
                bg: Colors.transparent,
                icon: CupertinoIcons.arrow_up_arrow_down,
                iconColor: textDark,
                onTap: () => HapticFeedback.selectionClick(),
              ),
            );

            segment = _TintedGlass(
              radius: 24,
              enabled: true,
              baseTint: segBg,
              darkenAlpha: darkenAlpha,
              child: _SegmentControl(
                bg: Colors.transparent,
                selectedBg: selBg, // оставляем базовую “кнопку”
                selectedText: textDark,
                unselectedText: textDark,
                tab: _tab,
                onSelect: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _tab = i);
                },
              ),
            );

            rightCircle = _TintedGlass(
              radius: 999,
              enabled: true,
              baseTint: circleBg,
              darkenAlpha: darkenAlpha,
              child: _CircleButton(
                bg: Colors.transparent,
                icon: CupertinoIcons.xmark,
                iconColor: textDark,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).maybePop();
                },
              ),
            );
          }

          return SizedBox(
            height: 46 + ovalToBottom + bottomSafe,
            child: Stack(
              children: [
                IgnorePointer(
                  child: AnimatedOpacity(
                    duration: Duration.zero,
                    opacity: showDim ? 1 : 0,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops: [0.0, 0.35, 1.0],
                          colors: [
                            Color(0xA8000000),
                            Color(0x52000000),
                            Color(0x00000000),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: ovalToBottom + bottomSafe),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        leftCircle,
                        const SizedBox(width: 12),
                        segment,
                        const SizedBox(width: 12),
                        rightCircle,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  final Color bg;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _CircleButton({
    required this.bg,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }
}

class _SegmentControl extends StatelessWidget {
  final Color bg;
  final Color selectedBg;
  final Color selectedText;
  final Color unselectedText;
  final int tab;
  final ValueChanged<int> onSelect;

  const _SegmentControl({
    required this.bg,
    required this.selectedBg,
    required this.selectedText,
    required this.unselectedText,
    required this.tab,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    const labels = ['Годы', 'Месяцы', 'Все'];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final selected = tab == i;

          return GestureDetector(
            onTap: () => onSelect(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: selected ? selectedBg : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                labels[i],
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: selected ? selectedText : unselectedText,
                  fontSize: 18, // "М" ≈ 14.4px
                  height: 1.0,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// ─────────────────────────────────────────────
/// Tile placeholders
/// ─────────────────────────────────────────────
class _ThumbTile extends StatelessWidget {
  final _GalleryItem item;
  final VoidCallback onTap;

  const _ThumbTile({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final r = math.Random(item.seed);

    final c1 = Color.fromARGB(255, 205 + r.nextInt(35), 205 + r.nextInt(35), 205 + r.nextInt(35));
    final c2 = Color.fromARGB(255, 230 + r.nextInt(20), 230 + r.nextInt(20), 230 + r.nextInt(20));

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [c2, c1],
              ),
            ),
          ),
          if (item.isVideo)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: CupertinoColors.black.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _formatDuration(item.duration),
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: CupertinoColors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final s = d.inSeconds;
    final mm = (s ~/ 60).toString();
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }
}

class _GalleryItem {
  final int id;
  final bool isVideo;
  final Duration duration;
  final int seed;

  _GalleryItem({
    required this.id,
    required this.isVideo,
    required this.duration,
    required this.seed,
  });
}