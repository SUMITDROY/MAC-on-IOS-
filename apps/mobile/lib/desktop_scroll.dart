import 'package:flutter/material.dart';

/// Moves the local viewport without sending any pointer input to the host.
class DesktopScroll extends StatelessWidget {
  const DesktopScroll({
    super.key,
    required this.controller,
    required this.contentHeight,
    required this.child,
  });

  final TransformationController controller;
  final double contentHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = constraints.maxHeight;
      return Stack(
        fit: StackFit.expand,
        children: [
          child,
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 34,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final matrix = controller.value;
                final total = contentHeight * matrix.getMaxScaleOnAxis();
                final overflow = total - viewport;
                if (overflow <= 0.5 || viewport < 48) {
                  return const SizedBox.shrink();
                }
                final thumb = (viewport * viewport / total).clamp(
                  32.0,
                  viewport - 8,
                );
                final travel = viewport - thumb;
                final offset = (-matrix.entry(1, 3)).clamp(0.0, overflow);
                void move(double y) {
                  final next = controller.value.clone();
                  next.setEntry(1, 3, -y.clamp(0.0, overflow));
                  controller.value = next;
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: (event) => move(
                    -controller.value.entry(1, 3) +
                        event.delta.dy * overflow / travel,
                  ),
                  onTapUp: (event) => move(
                    (event.localPosition.dy - thumb / 2) * overflow / travel,
                  ),
                  child: Semantics(
                    label: 'Scroll desktop view',
                    onIncrease: () => move(offset + viewport / 2),
                    onDecrease: () => move(offset - viewport / 2),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          left: 12,
                          right: 12,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black38,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                        Positioned(
                          top: offset / overflow * travel,
                          height: thumb,
                          left: 13,
                          right: 13,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              border: Border.all(color: Colors.black54),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      );
    },
  );
}
