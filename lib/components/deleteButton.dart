import 'dart:math' as math;
import 'package:flutter/material.dart';

class DeleteButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final double size;
  final Color color;

  const DeleteButton({
    super.key,
    required this.onPressed,
    this.size = 48,
    this.color = Colors.red,
  });

  @override
  State<DeleteButton> createState() => _DeleteButtonState();
}

class _DeleteButtonState extends State<DeleteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _wiggleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.9), weight: 40),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.05), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 1.05, end: 1.0), weight: 25),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _wiggleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.14), weight: 25),
      TweenSequenceItem(tween: Tween(begin: -0.14, end: 0.14), weight: 35),
      TweenSequenceItem(tween: Tween(begin: 0.14, end: -0.07), weight: 25),
      TweenSequenceItem(tween: Tween(begin: -0.07, end: 0.0), weight: 15),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    _controller.forward(from: 0.0);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = widget.onPressed != null;
    final Color effectiveColor =
        isEnabled ? widget.color : widget.color.withOpacity(0.35);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Transform.rotate(
            angle: _wiggleAnimation.value * math.pi,
            child: child,
          ),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isEnabled ? _handleTap : null,
          customBorder: const CircleBorder(),
          splashColor: effectiveColor.withOpacity(0.2),
          highlightColor: effectiveColor.withOpacity(0.1),
          child: Ink(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: effectiveColor.withOpacity(0.06),
              border: Border.all(color: effectiveColor, width: 2),
            ),
            child: Icon(
              Icons.delete_outline_rounded,
              color: effectiveColor,
              size: widget.size * 0.52,
            ),
          ),
        ),
      ),
    );
  }
}