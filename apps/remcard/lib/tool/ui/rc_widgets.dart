import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'rc_tokens.dart';

/// Primary (filled accent) or secondary (paper + line) button, 56 high,
/// radius 10, 17/24 semibold. Press = scale .98 in 120 ms.
class RcButton extends StatefulWidget {
  const RcButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.secondary = false,
    this.danger = false,
    this.loading = false,
    this.height = 56,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool danger;
  final bool loading;
  final double height;

  @override
  State<RcButton> createState() => _RcButtonState();
}

class _RcButtonState extends State<RcButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final enabled = widget.onPressed != null && !widget.loading;
    final Color bg, fg;
    Border? border;
    if (!enabled) {
      bg = widget.loading ? c.accent.withValues(alpha: .82) : c.line.withValues(alpha: .7);
      fg = widget.loading ? c.onAccent : c.muted;
    } else if (widget.secondary) {
      bg = _down ? Color.lerp(c.paper, c.ink, .06)! : c.paper;
      fg = widget.danger ? c.danger : c.ink;
      border = Border.all(color: c.line);
    } else {
      bg = _down ? Color.lerp(c.accent, Colors.black, .18)! : c.accent;
      fg = c.onAccent;
    }
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedScale(
          scale: _down ? .98 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            height: widget.height,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(RcRadius.control),
              border: border,
            ),
            child: ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.loading) ...[
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(fg),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ] else if (widget.icon != null) ...[
                    Icon(widget.icon, size: 19, color: fg),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: RcText.action(fg)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text-only action (accent), at least 44 pt tall.
class RcLink extends StatelessWidget {
  const RcLink({super.key, required this.label, this.icon, this.onPressed, this.color});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final fg = color ?? c.accent;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(RcRadius.control),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 6)],
              Text(label, style: sys(14, FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Labelled input: label inside the field, min height 64, radius 10.
/// Idle = line border, focus = 2 pt accent, error = dashed-looking danger
/// border plus the repair text underneath (never colour alone).
class RcField extends StatelessWidget {
  const RcField({
    super.key,
    required this.label,
    required this.controller,
    this.error,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.big = false,
    this.keyboardType,
    this.onSubmitted,
    this.textInputAction,
  });

  final String label;
  final TextEditingController controller;
  final String? error;
  final bool autofocus;
  final int? maxLines;
  final int? minLines;
  final bool big;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    OutlineInputBorder b(Color col, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(RcRadius.control),
          borderSide: BorderSide(color: col, width: w),
        );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLines: maxLines,
      minLines: minLines,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      textCapitalization: TextCapitalization.sentences,
      style: big ? nunito(22, FontWeight.w600, color: c.ink) : RcText.body(c).copyWith(fontSize: 17),
      cursorColor: c.accent,
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: RcText.small(c, w: FontWeight.w600),
        floatingLabelStyle: RcText.small(c, w: FontWeight.w600),
        filled: true,
        fillColor: c.paper,
        contentPadding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
        enabledBorder: b(error != null ? c.danger : c.line, error != null ? 2 : 1),
        focusedBorder: b(error != null ? c.danger : c.accent, 2),
        errorText: error,
        errorStyle: sys(13, FontWeight.w500, color: c.danger),
        errorBorder: b(c.danger, 2),
        focusedErrorBorder: b(c.danger, 2),
      ),
    );
  }
}

/// Chip: 44 high, radius 10; selected = soft fill + accent border.
class RcChip extends StatelessWidget {
  const RcChip({super.key, required this.label, this.selected = false, this.onTap, this.sub});

  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(RcRadius.control),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.soft : c.paper,
            borderRadius: BorderRadius.circular(RcRadius.control),
            border: Border.all(color: selected ? c.accent : c.line, width: selected ? 1.5 : 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: sys(15, FontWeight.w600, color: selected ? c.accent : c.ink)),
              if (sub != null)
                Text(sub!, style: sys(12, FontWeight.w400, color: selected ? c.accent : c.muted, tabular: true)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary screen header: back chevron, centred title, optional trailing.
class RcTopBar extends StatelessWidget implements PreferredSizeWidget {
  const RcTopBar({super.key, this.title, this.trailing, this.close = false, this.onBack});

  final String? title;
  final Widget? trailing;
  final bool close;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final back = IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onBack ?? () => Navigator.of(context).maybePop(),
      icon: Icon(close ? Icons.close : Icons.chevron_left, color: c.ink, size: close ? 24 : 30),
    );
    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: 56,
        child: Row(
          children: [
            const SizedBox(width: 6),
            if (!close) back else const SizedBox(width: 48),
            Expanded(
              child: Text(title ?? '',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: nunito(17, FontWeight.w700, color: c.ink)),
            ),
            SizedBox(width: 48, child: close ? back : trailing),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

/// Row with title / subtitle and a trailing widget; min 58 high.
class RcRow extends StatelessWidget {
  const RcRow({super.key, required this.title, this.subtitle, this.trailing, this.onTap, this.leading});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: sys(16, FontWeight.w600, color: c.ink)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: RcText.small(c)),
                  ],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Info note: soft fill, info icon, 13/20 text.
class RcNote extends StatelessWidget {
  const RcNote({super.key, required this.text, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(RcRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: c.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: RcText.small(c).copyWith(color: c.ink))),
        ],
      ),
    );
  }
}

int _toastSeq = 0;

/// Dark toast (13/20, radius 10) with an optional action.
void rcToast(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final c = RcColors.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // A snackbar with an action no longer times out on its own: the "Card
  // deleted · Undo" toast stayed up forever and covered the bottom buttons
  // of every screen after it (home "Add a deck" could not be tapped).
  // Dismiss it after the usual 4 s, unless a newer toast replaced it.
  final token = ++_toastSeq;
  if (action != null) {
    Future<void>.delayed(const Duration(seconds: 5), () {
      if (token == _toastSeq && messenger.mounted) messenger.hideCurrentSnackBar();
    });
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF213A34),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RcRadius.control)),
      content: Row(children: [
        const Icon(Icons.check, color: Colors.white, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: sys(14, FontWeight.w500, color: Colors.white))),
      ]),
      action: action == null
          ? null
          : SnackBarAction(label: action, textColor: c.soft, onPressed: onAction ?? () {}),
    ));
}

/// Bottom sheet with top radius 28 and padding 24.
Future<T?> rcSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final c = RcColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(RcRadius.sheet)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(24, 10, 24, 24 + MediaQuery.of(ctx).viewInsets.bottom +
          MediaQuery.of(ctx).viewPadding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Text(title, style: RcText.section(c))),
            IconButton(
              tooltip: MaterialLocalizations.of(ctx).closeButtonTooltip,
              onPressed: () => Navigator.pop(ctx),
              icon: Icon(Icons.close, color: c.ink),
            ),
          ]),
          const SizedBox(height: 12),
          // Long content (a Pro user's twenty decks) scrolls instead of
          // pushing its last rows off-screen.
          Flexible(child: SingleChildScrollView(child: builder(ctx))),
        ],
      ),
    ),
  );
}
