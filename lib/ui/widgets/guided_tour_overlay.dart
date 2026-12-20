import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class GuidedTourStep {
  const GuidedTourStep({
    required this.targetKey,
    required this.title,
    required this.description,
    this.onStepEnter,
  });

  final GlobalKey targetKey;
  final String title;
  final String description;
  final FutureOr<void> Function()? onStepEnter;
}

class GuidedTourOverlay extends StatefulWidget {
  const GuidedTourOverlay({
    super.key,
    required this.steps,
    required this.onFinish,
    required this.child,
    required this.isActive,
  });

  final List<GuidedTourStep> steps;
  final VoidCallback onFinish;
  final Widget child;
  final bool isActive;

  @override
  State<GuidedTourOverlay> createState() => _GuidedTourOverlayState();
}

class _GuidedTourOverlayState extends State<GuidedTourOverlay> {
  final FocusNode _focusNode = FocusNode();
  int _currentIndex = 0;
  Rect? _targetRect;

  @override
  void initState() {
    super.initState();
    if (widget.isActive && widget.steps.isNotEmpty) {
      _activateStep(0);
    }
  }

  @override
  void didUpdateWidget(covariant GuidedTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive && widget.steps.isNotEmpty) {
      _currentIndex = 0;
      _activateStep(0);
    } else if (!widget.isActive && oldWidget.isActive) {
      _targetRect = null;
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _activateStep(int index) async {
    if (index < 0 || index >= widget.steps.length) return;
    setState(() {
      _currentIndex = index;
    });
    await widget.steps[index].onStepEnter?.call();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureTarget();
      _focusNode.requestFocus();
    });
  }

  void _measureTarget() {
    if (!widget.isActive || widget.steps.isEmpty) return;
    final key = widget.steps[_currentIndex].targetKey;
    final ctx = key.currentContext;
    if (ctx == null) {
      setState(() => _targetRect = null);
      return;
    }
    final renderBox = ctx.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) {
      setState(() => _targetRect = null);
      return;
    }
    final offset = renderBox.localToGlobal(Offset.zero);
    setState(() {
      _targetRect = offset & renderBox.size;
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!widget.isActive) return KeyEventResult.ignored;
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onFinish();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive || widget.steps.isEmpty) {
      return widget.child;
    }

    final step = widget.steps[_currentIndex];
    final isFirst = _currentIndex == 0;
    final isLast = _currentIndex == widget.steps.length - 1;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Stack(
        children: [
          widget.child,
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: CustomPaint(
                painter: _SpotlightPainter(
                  targetRect: _targetRect,
                  scrimColor: AppTheme.isDark
                      ? AppTheme.scaffoldBg.withValues(alpha: 0.78)
                      : AppTheme.textPrimary.withValues(alpha: 0.52),
                  borderColor: AppTheme.accent,
                ),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              const cardWidth = 380.0;
              const margin = 16.0;
              final rect = _targetRect;

              double left = (constraints.maxWidth - cardWidth) / 2;
              double top = (constraints.maxHeight - 220) / 2;

              if (rect != null) {
                left = (rect.left + rect.width / 2 - cardWidth / 2).clamp(
                  margin,
                  (constraints.maxWidth - cardWidth - margin).clamp(
                    margin,
                    double.infinity,
                  ),
                );
                final spaceBelow = constraints.maxHeight - rect.bottom;
                if (spaceBelow >= 230) {
                  top = rect.bottom + 14;
                } else {
                  top = (rect.top - 220).clamp(
                    margin,
                    constraints.maxHeight - 230,
                  );
                }
              }

              return Stack(
                children: [
                  Positioned(
                    left: left,
                    top: top,
                    width: cardWidth,
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.accent.withValues(alpha: 0.7),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.scaffoldBg.withValues(alpha: 0.45),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.accent.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'Step ${_currentIndex + 1} of ${widget.steps.length}',
                                    style: TextStyle(
                                      color: AppTheme.accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: widget.onFinish,
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.textSecondary,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                  ),
                                  child: const Text(
                                    'End Demo',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              step.title,
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              step.description,
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 13,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (!isFirst)
                                  OutlinedButton(
                                    onPressed: () =>
                                        _activateStep(_currentIndex - 1),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.textPrimary,
                                      side: BorderSide(color: AppTheme.border),
                                    ),
                                    child: const Text('Back'),
                                  ),
                                if (!isFirst) const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: isLast
                                      ? widget.onFinish
                                      : () => _activateStep(_currentIndex + 1),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.accent,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(
                                    isLast ? 'Finish & Clear' : 'Next',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({
    required this.targetRect,
    required this.scrimColor,
    required this.borderColor,
  });

  final Rect? targetRect;
  final Color scrimColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fullPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    if (targetRect == null) {
      canvas.drawPath(fullPath, Paint()..color = scrimColor);
      return;
    }

    final cutoutRRect = RRect.fromRectAndRadius(
      targetRect!.inflate(6),
      const Radius.circular(8),
    );
    final cutoutPath = Path()..addRRect(cutoutRRect);
    final overlayPath = Path.combine(
      PathOperation.difference,
      fullPath,
      cutoutPath,
    );

    canvas.drawPath(overlayPath, Paint()..color = scrimColor);
    canvas.drawRRect(
      cutoutRRect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.borderColor != borderColor;
  }
}
