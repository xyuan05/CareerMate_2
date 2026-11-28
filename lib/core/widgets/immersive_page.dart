import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'app_photo.dart';

/// The page layout used by every signed-in screen: a full-bleed photo header that
/// collapses into a slim dark bar as you scroll, with the content on a rounded sheet
/// that overlaps the bottom of the photo. Children fade and slide in one by one.
class ImmersivePage extends StatelessWidget {
  const ImmersivePage({
    super.key,
    required this.title,
    required this.image,
    required this.children,
    this.eyebrow,
    this.description,
    this.imageAlignment = Alignment.center,
    this.trailing,
    this.headerBottom,
    this.actions = const [],
    this.onRefresh,
    this.expandedHeight = 280,
  });

  final String title;
  final String image;
  final List<Widget> children;
  final String? eyebrow;
  final String? description;
  final Alignment imageAlignment;

  /// Shown next to the large title (e.g. an avatar).
  final Widget? trailing;

  /// Extra content at the bottom of the header (e.g. a progress panel).
  final Widget? headerBottom;

  /// Buttons in the top bar; use [GlassIconButton] so they read over the photo.
  final List<Widget> actions;

  final Future<void> Function()? onRefresh;
  final double expandedHeight;

  static const _sheetOverlap = 26.0;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final topInset = MediaQuery.paddingOf(context).top;

    final scroll = CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight: expandedHeight,
          backgroundColor: AppColors.ink,
          surfaceTintColor: Colors.transparent,
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          automaticallyImplyLeading: false,
          leadingWidth: 64,
          leading: canPop
              ? Center(
                  child: GlassIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                )
              : null,
          actions: [...actions, const SizedBox(width: 12)],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(_sheetOverlap),
            child: Container(
              height: _sheetOverlap,
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(_sheetOverlap + 4),
                ),
              ),
            ),
          ),
          flexibleSpace: LayoutBuilder(
            builder: (context, constraints) {
              final minExtent = topInset + kToolbarHeight + _sheetOverlap;
              final maxExtent = topInset + expandedHeight;
              final t =
                  ((constraints.maxHeight - minExtent) /
                          (maxExtent - minExtent))
                      .clamp(0.0, 1.0);
              return _Header(
                t: t,
                topInset: topInset,
                canPop: canPop,
                actionCount: actions.length,
                title: title,
                eyebrow: eyebrow,
                description: description,
                image: image,
                imageAlignment: imageAlignment,
                trailing: trailing,
                headerBottom: headerBottom,
              );
            },
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
          sliver: SliverList.builder(
            itemCount: children.length,
            itemBuilder: (context, i) => Entrance(index: i, child: children[i]),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: onRefresh == null
          ? scroll
          : RefreshIndicator(
              onRefresh: onRefresh!,
              edgeOffset: topInset + kToolbarHeight,
              child: scroll,
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.t,
    required this.topInset,
    required this.canPop,
    required this.actionCount,
    required this.title,
    required this.eyebrow,
    required this.description,
    required this.image,
    required this.imageAlignment,
    required this.trailing,
    required this.headerBottom,
  });

  /// 1 = fully expanded, 0 = collapsed to the top bar.
  final double t;
  final double topInset;
  final bool canPop;
  final int actionCount;
  final String title;
  final String? eyebrow;
  final String? description;
  final String image;
  final Alignment imageAlignment;
  final Widget? trailing;
  final Widget? headerBottom;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bigOpacity = Curves.easeIn.transform(
      ((t - 0.35) / 0.65).clamp(0.0, 1.0),
    );
    final smallOpacity = (1 - t * 2.2).clamp(0.0, 1.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        ShadedPhoto(image, alignment: imageAlignment, fromBottom: true),
        // Keeps the status bar and top buttons readable over bright photos.
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment(0, -0.2),
              colors: [Color(0x990E1325), Color(0x000E1325)],
            ),
          ),
        ),
        // Fades to a solid bar as the header collapses.
        ColoredBox(color: AppColors.ink.withValues(alpha: (1 - t) * 0.9)),
        Positioned(
          left: 20,
          right: 20,
          bottom: ImmersivePage._sheetOverlap + 18,
          child: IgnorePointer(
            ignoring: bigOpacity < 0.5,
            child: Opacity(
              opacity: bigOpacity,
              child: Transform.translate(
                offset: Offset(0, 14 * (1 - bigOpacity)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (eyebrow != null) ...[
                      Text(
                        eyebrow!.toUpperCase(),
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontSize: 28,
                              letterSpacing: -0.8,
                              height: 1.1,
                            ),
                          ),
                        ),
                        if (trailing != null) ...[
                          const SizedBox(width: 12),
                          trailing!,
                        ],
                      ],
                    ),
                    if (description != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        description!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (headerBottom != null) ...[
                      const SizedBox(height: 14),
                      headerBottom!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        // Small title shown in the collapsed bar (built only once it is visible, so
        // the title is not announced twice by screen readers).
        if (smallOpacity > 0)
          Positioned(
            top: topInset,
            left: canPop ? 68 : 20,
            right: 20 + actionCount * 52.0,
            height: kToolbarHeight,
            child: IgnorePointer(
              child: Opacity(
                opacity: smallOpacity,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontSize: 17,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Round frosted-glass button that stays readable over photos.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.color = Colors.white,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: Colors.white.withValues(alpha: 0.16),
            shape: CircleBorder(
              side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: InkWell(
              onTap: onPressed,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 42,
                height: 42,
                child: Icon(
                  icon,
                  size: 21,
                  color: onPressed == null
                      ? color.withValues(alpha: 0.4)
                      : color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted-glass pill with a short label, for text actions over photos.
class GlassTextButton extends StatelessWidget {
  const GlassTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = Colors.white,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(21),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: Colors.white.withValues(alpha: 0.16),
          shape: StadiumBorder(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: InkWell(
            onTap: onPressed,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
              child: Text(
                label,
                style: TextStyle(
                  color: onPressed == null
                      ? color.withValues(alpha: 0.4)
                      : color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides its child in, staggered by [index], the first time it is built.
class Entrance extends StatelessWidget {
  const Entrance({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = (index.clamp(0, 8)) * 60;
    const length = 420;
    final total = delay + length;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - v)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
