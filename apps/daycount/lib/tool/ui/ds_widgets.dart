import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'ds_tokens.dart';

/// Primary (filled accent) or secondary (paper + line) button, 56 high,
/// radius 10, 17/24 semibold. Press = scale .98 in 120 ms.
class DsButton extends StatefulWidget {
  const DsButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.secondary = false,
    this.loading = false,
    this.danger = false,
    this.height = 56,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool loading;
  final bool danger;
  final double height;

  @override
  State<DsButton> createState() => _DsButtonState();
}

class _DsButtonState extends State<DsButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final enabled = widget.onPressed != null && !widget.loading;
    final pressed = enabled && _down;
    final Color bg, fg;
    Border? border;
    if (widget.loading) {
      bg = c.accent.withValues(alpha: .72);
      fg = c.onAccent;
    } else if (!enabled) {
      bg = c.line.withValues(alpha: .7);
      fg = c.muted;
    } else if (widget.secondary) {
      bg = pressed ? Color.lerp(c.paper, c.ink, .08)! : c.paper;
      fg = widget.danger ? c.danger : c.ink;
      border = Border.all(color: c.line);
    } else {
      bg = pressed ? Color.lerp(c.accent, Colors.black, .18)! : c.accent;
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
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: pressed ? .98 : 1,
          duration: const Duration(milliseconds: 120),
          child: Container(
            height: widget.height,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(DsRadius.control),
              border: border,
            ),
            child: ExcludeSemantics(
              child: widget.loading
                  ? SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: fg,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(widget.icon, size: 19, color: fg),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DsText.action(fg),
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
}

/// Text-only action (accent), at least 44 pt tall.
class DsLink extends StatelessWidget {
  const DsLink({super.key, required this.label, this.icon, this.onPressed, this.color, this.trailingIcon});

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final fg = color ?? c.accent;
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(DsRadius.control),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          // Bounded (a Column, a full-width slot): the label may wrap.
          // Unbounded (inside another Row): it sizes to its text.
          child: LayoutBuilder(
            builder: (context, box) {
              final text = Text(label, style: sys(15, FontWeight.w600, color: fg), textAlign: TextAlign.center);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: 17, color: fg), const SizedBox(width: 6)],
                  if (box.hasBoundedWidth) Flexible(child: text) else text,
                  if (trailingIcon != null) ...[const SizedBox(width: 4), Icon(trailingIcon, size: 18, color: fg)],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Labelled input: the label sits inside the box above the text (never on
/// the border), min height 64. Idle = line border, focus = 2 pt accent,
/// error = 2 pt danger border plus the repair text underneath (never colour
/// alone).
class DsField extends StatefulWidget {
  const DsField({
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
  State<DsField> createState() => _DsFieldState();
}

class _DsFieldState extends State<DsField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final err = widget.error != null;
    final focused = _focus.hasFocus;
    final borderColor = err ? c.danger : (focused ? c.accent : c.line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: _focus.requestFocus,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minHeight: 64),
            padding: EdgeInsets.fromLTRB(err || focused ? 15 : 16, err || focused ? 9 : 10,
                err || focused ? 15 : 16, err || focused ? 9 : 10),
            decoration: BoxDecoration(
              color: c.paper,
              borderRadius: BorderRadius.circular(DsRadius.control),
              border: Border.all(color: borderColor, width: err || focused ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.label, style: DsText.small(c, w: FontWeight.w500).copyWith(color: err ? c.danger : c.muted)),
                const SizedBox(height: 2),
                TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  maxLines: widget.maxLines,
                  minLines: widget.minLines,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  onSubmitted: widget.onSubmitted,
                  textCapitalization: TextCapitalization.sentences,
                  style: widget.big ? display(22, FontWeight.w600, color: c.ink) : sys(17, FontWeight.w400, height: 24, color: c.ink),
                  cursorColor: c.accent,
                  decoration: const InputDecoration.collapsed(hintText: null),
                ),
              ],
            ),
          ),
        ),
        if (err) ...[
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.error_outline, size: 16, color: c.danger),
            const SizedBox(width: 6),
            Expanded(child: Text(widget.error!, style: sys(13, FontWeight.w500, color: c.danger))),
          ]),
        ],
      ],
    );
  }
}

/// Chip: 44 high, radius 10; selected = soft fill + accent border.
class DsChip extends StatelessWidget {
  const DsChip({super.key, required this.label, this.selected = false, this.onTap, this.sub});

  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DsRadius.control),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? c.soft : c.paper,
            borderRadius: BorderRadius.circular(DsRadius.control),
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
class DsTopBar extends StatelessWidget implements PreferredSizeWidget {
  const DsTopBar({super.key, this.title, this.trailing, this.close = false, this.onBack});

  final String? title;
  final Widget? trailing;
  final bool close;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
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
            SizedBox(width: 64, child: Align(alignment: Alignment.centerLeft, child: close ? null : back)),
            Expanded(
              child: Text(title ?? '',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sys(17, FontWeight.w600, color: c.ink)),
            ),
            SizedBox(width: 64, child: Align(alignment: Alignment.centerRight, child: close ? back : trailing)),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

/// Row with title / subtitle and a trailing widget; min 58 high.
class DsRow extends StatelessWidget {
  const DsRow({super.key, required this.title, this.subtitle, this.trailing, this.onTap, this.leading});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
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
                    Text(subtitle!, style: DsText.small(c)),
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
class DsNote extends StatelessWidget {
  const DsNote({super.key, required this.text, this.icon = Icons.info_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(DsRadius.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: c.muted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: DsText.small(c).copyWith(color: c.ink))),
        ],
      ),
    );
  }
}

/// Dark toast (13/20, radius 10) with an optional action.
void dsToast(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final c = DsColors.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      // An Undo toast must still time out: Flutter keeps a snackbar with an
      // action on screen until it is tapped, so a stale "Undo" followed the
      // user across screens and covered the paywall's links.
      persist: false,
      backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF514A43) : const Color(0xFF322E2B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(DsRadius.control)),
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
Future<T?> dsSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final c = DsColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(DsRadius.sheet)),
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
            Expanded(child: Text(title, style: DsText.section(c))),
            IconButton(
              tooltip: MaterialLocalizations.of(ctx).closeButtonTooltip,
              onPressed: () => Navigator.pop(ctx),
              icon: Icon(Icons.close, color: c.ink),
            ),
          ]),
          const SizedBox(height: 12),
          builder(ctx),
        ],
      ),
    ),
  );
}
