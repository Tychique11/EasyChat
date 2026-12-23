import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

/// Structure de page commune à presque tous les écrans EasyChat :
/// - bandeau supérieur coloré (`#2451D6` en clair, `#0E0F12` en sombre)
/// - feuille inférieure arrondie (`borderRadius: 32`, `borderTop: 1px`)
class EasyChatHeaderSheet extends StatelessWidget {
  const EasyChatHeaderSheet({
    super.key,
    required this.header,
    required this.child,
    this.sheetPadding = EdgeInsets.zero,
    this.headerPadding = const EdgeInsets.fromLTRB(24, 20, 24, 18),
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget header;
  final Widget child;
  final EdgeInsetsGeometry sheetPadding;
  final EdgeInsetsGeometry headerPadding;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final headerColor = context.ecHeader;
    final canvasColor = context.ecCanvas;
    final borderColor = context.ecBorder;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: canvasColor,
        systemNavigationBarIconBrightness: context.isDarkMode
            ? Brightness.light
            : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: headerColor,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        bottomNavigationBar: bottomNavigationBar == null
            ? null
            : ColoredBox(color: canvasColor, child: bottomNavigationBar),
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(padding: headerPadding, child: header),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: canvasColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                  border: Border(top: BorderSide(color: borderColor, width: 1)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(padding: sheetPadding, child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton retour circulaire `44×44` placé dans le bandeau coloré.
class EasyChatHeaderBackButton extends StatelessWidget {
  const EasyChatHeaderBackButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Retour',
  });

  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return EasyChatHeaderCircleButton(
      icon: Icons.chevron_left_rounded,
      iconSize: 26,
      tooltip: tooltip,
      onPressed: onPressed,
    );
  }
}

/// Bouton circulaire `44×44` transparent à bordure utilisé dans le bandeau.
class EasyChatHeaderCircleButton extends StatelessWidget {
  const EasyChatHeaderCircleButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.iconSize = 22,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final borderColor = context.ecHeaderBackBorder;
    final fg = context.ecHeaderFg;

    final button = Material(
      color: Colors.transparent,
      shape: CircleBorder(side: BorderSide(color: borderColor, width: 1)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: iconSize, color: fg),
        ),
      ),
    );

    if (tooltip == null) return button;
    return Tooltip(message: tooltip!, child: button);
  }
}

/// En-tête standard : bouton retour optionnel, titre `28px`, sous-titre `14px`.
class EasyChatHeaderTitle extends StatelessWidget {
  const EasyChatHeaderTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = false,
    this.onBack,
    this.backTooltip = 'Retour',
    this.trailing,
    this.bottom,
  });

  final String title;
  final String? subtitle;
  final bool showBack;
  final VoidCallback? onBack;
  final String backTooltip;
  final Widget? trailing;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final fg = context.ecHeaderFg;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showBack || trailing != null) ...[
          Row(
            children: [
              if (showBack)
                EasyChatHeaderBackButton(
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  tooltip: backTooltip,
                ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
        ],
        Text(
          title,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: fg,
            height: 1.15,
            letterSpacing: -0.4,
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 14,
              color: fg.withValues(alpha: 0.92),
              height: 1.35,
            ),
          ),
        ],
        if (bottom != null) ...[const SizedBox(height: 14), bottom!],
      ],
    );
  }
}

/// Carte arrondie `20px` avec bordure `1px` fidèle aux maquettes HTML.
class EasyChatCard extends StatelessWidget {
  const EasyChatCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    this.borderRadius = 20,
    this.borderColor,
    this.borderWidth = 1,
    this.color,
    this.margin,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final Color? color;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final card = Material(
      color: color ?? context.ecSurface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: borderColor ?? context.ecBorder,
          width: borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(padding: padding, child: child),
            ),
    );
    if (margin == null) return card;
    return Padding(padding: margin!, child: card);
  }
}

/// Avatar circulaire doux (`#DBE4FF`/`#1E3A8A` en clair, `#2C3038`/`#F5F6F7` en sombre).
class EasyChatAvatar extends StatelessWidget {
  const EasyChatAvatar({
    super.key,
    required this.label,
    this.size = 48,
    this.photoUrl,
    this.fontSize,
  });

  final String label;
  final double size;
  final String? photoUrl;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = photoUrl != null && photoUrl!.isNotEmpty;
    final resolvedFontSize =
        fontSize ??
        (size >= 110
            ? 36
            : size >= 80
            ? 28
            : 15);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.ecSoft,
        shape: BoxShape.circle,
        image: hasPhoto
            ? DecorationImage(
                image: ResizeImage(
                  NetworkImage(photoUrl!),
                  width: (size * 2).round(),
                  height: (size * 2).round(),
                  policy: ResizeImagePolicy.fit,
                ),
                fit: BoxFit.cover,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: hasPhoto
          ? null
          : Text(
              label,
              style: TextStyle(
                color: context.ecOnSoft,
                fontSize: resolvedFontSize,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

/// Bouton pilule pleine largeur (`height: 52`, `radius: 26`), primaire ou contour.
class EasyChatPillButton extends StatelessWidget {
  const EasyChatPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.loading = false,
    this.height = 52,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool loading;
  final double height;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final bg = primary ? context.ecPrimary : context.ecSurface;
    final fg = primary ? context.ecOnPrimary : context.ecText;
    final border = primary
        ? BorderSide.none
        : BorderSide(color: context.ecBorder);

    final button = SizedBox(
      width: fullWidth ? double.infinity : null,
      height: height,
      child: Material(
        color: onPressed == null ? bg.withValues(alpha: 0.6) : bg,
        shape: StadiumBorder(side: border),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onPressed,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: fg,
                    ),
                  )
                : Text(
                    label,
                    style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
    return button;
  }
}

/// Barre d'onde audio minimaliste (utilisée dans Discussion et Vocal).
class EasyChatWaveform extends StatelessWidget {
  const EasyChatWaveform({
    super.key,
    required this.color,
    this.height = 28,
    this.strokeWidth = 3,
    this.bars = const [
      0.42,
      0.72,
      0.50,
      0.88,
      0.60,
      0.28,
      0.78,
      0.96,
      0.58,
      0.30,
      0.72,
      0.52,
      0.84,
      0.44,
      0.66,
      0.28,
    ],
  });

  final Color color;
  final double height;
  final double strokeWidth;
  final List<double> bars;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final ratio in bars)
            Container(
              width: strokeWidth,
              height: (height * ratio).clamp(4.0, height),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(strokeWidth),
              ),
            ),
        ],
      ),
    );
  }
}
