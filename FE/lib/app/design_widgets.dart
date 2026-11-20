import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app_theme.dart';

/// Transient messages share one compact style and replace queued notices.
void showAppNotice(ScaffoldMessengerState messenger, String message) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        content: Text(message),
      ),
    );
}

class DesignIcon extends StatelessWidget {
  const DesignIcon(this.name, {super.key, this.size = 24, this.color});
  final String name;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: SvgPicture.asset(
      'assets/figma/$name.svg',
      excludeFromSemantics: true,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color!, BlendMode.srcIn),
    ),
  );
}

/// Original image with the crop used by the Figma logo frame.
class FindItLogo extends StatelessWidget {
  const FindItLogo({super.key, this.compact = false});
  final bool compact;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'FindIt',
    image: true,
    child: SizedBox(
      width: compact ? 92.4 : 148.4,
      height: compact ? 36.3 : 58.3,
      child: FittedBox(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 148.4,
          height: 58.3,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: -36.04,
                  top: -7.42,
                  width: 212,
                  height: 159,
                  child: Image.asset(
                    'assets/figma/logo.png',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          height: 1.25,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      child,
    ],
  );
}

class DesignBackButton extends StatelessWidget {
  const DesignBackButton({super.key, this.onPressed, this.enabled = true});
  final VoidCallback? onPressed;
  final bool enabled;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: enabled
        ? onPressed ?? () => Navigator.of(context).maybePop()
        : null,
    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
  );
}

class ListStatePanel extends StatelessWidget {
  const ListStatePanel({
    super.key,
    required this.title,
    this.message,
    this.action,
    this.error = false,
    this.loading = false,
  });
  final String title;
  final String? message;
  final Widget? action;
  final bool error;
  final bool loading;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: error || loading ? Colors.white : AppTheme.surface,
      borderRadius: BorderRadius.circular(16),
      border: error || loading ? Border.all(color: AppTheme.border) : null,
    ),
    child: Column(
      children: [
        if (loading)
          const SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          DesignIcon(error ? 'alert' : 'package_open', size: error ? 20 : 28),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        if (message != null) ...[
          const SizedBox(height: 8),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (action != null) ...[
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: action),
        ],
      ],
    ),
  );
}
