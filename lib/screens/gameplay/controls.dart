import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Touch button that reports held/released. Uses raw pointers so several
/// buttons work at once (move + jump) and there is no tap delay.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onChanged,
    this.size = 76,
    this.color = EchoColors.text,
    this.badge,
  });
  final IconData icon;
  final String label;
  final ValueChanged<bool> onChanged;
  final double size;
  final Color color;
  final String? badge;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  int _pointers = 0;

  void _set(int delta) {
    final was = _pointers > 0;
    _pointers = (_pointers + delta).clamp(0, 10);
    final now = _pointers > 0;
    if (was != now) {
      setState(() {});
      widget.onChanged(now);
    }
  }

  @override
  Widget build(BuildContext context) {
    final down = _pointers > 0;
    final c = widget.color;
    return Semantics(
      button: true,
      label: widget.label,
      onTap: () {
        widget.onChanged(true);
        Future.delayed(const Duration(milliseconds: 120), () => widget.onChanged(false));
      },
      child: Listener(
        onPointerDown: (_) => _set(1),
        onPointerUp: (_) => _set(-1),
        onPointerCancel: (_) => _set(-1),
        behavior: HitTestBehavior.opaque,
        child: AnimatedScale(
          scale: down ? 0.92 : 1,
          duration: const Duration(milliseconds: 80),
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (down ? c.withValues(alpha: 0.3) : EchoColors.panel.withValues(alpha: 0.55)),
              border: Border.all(color: c.withValues(alpha: down ? 0.95 : 0.45), width: 2),
              boxShadow: down ? [BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 18)] : null,
            ),
            child: Stack(alignment: Alignment.center, children: [
              Icon(widget.icon, color: c, size: widget.size * 0.42),
              if (widget.badge != null)
                Positioned(
                  bottom: widget.size * 0.1,
                  child: Text(widget.badge!,
                      style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Small round icon button for the top bar.
class BarButton extends StatelessWidget {
  const BarButton({super.key, required this.icon, required this.tooltip, required this.onTap, this.color = EchoColors.text});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          label: tooltip,
          child: InkResponse(
            onTap: onTap,
            radius: 26,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: EchoColors.panel.withValues(alpha: 0.7),
                border: Border.all(color: color.withValues(alpha: onTap == null ? 0.15 : 0.4)),
              ),
              child: Icon(icon, size: 22, color: onTap == null ? color.withValues(alpha: 0.3) : color),
            ),
          ),
        ),
      );
}
