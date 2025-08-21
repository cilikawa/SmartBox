import 'package:flutter/material.dart';

class BubbleMenu extends StatefulWidget {
  final Widget child;
  final List<BubbleMenuItem> items;
  final Offset targetOffset;

  const BubbleMenu({
    super.key,
    required this.child,
    required this.items,
    required this.targetOffset,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    required Widget child,
    required List<BubbleMenuItem> items,
    required Offset targetOffset,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.black12,
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) {
        return BubbleMenu(
          child: child,
          items: items,
          targetOffset: targetOffset,
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: child,
        );
      },
    );
  }

  @override
  State<BubbleMenu> createState() => _BubbleMenuState();
}

class _BubbleMenuState extends State<BubbleMenu> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutQuart,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 获取屏幕尺寸
    final Size screenSize = MediaQuery.of(context).size;
    final double bubbleWidth = 160.0; // 气泡菜单的宽度
    final double bubbleHeight = 120.0; // 气泡菜单的预估高度

    // 计算气泡菜单的位置，确保不会超出屏幕边界
    double left = widget.targetOffset.dx - bubbleWidth / 2;
    double top = widget.targetOffset.dy - bubbleHeight - 20; // 上方偏移，为三角形预留空间

    // 确保左边界不会超出屏幕
    if (left < 16) {
      left = 16;
    }
    // 确保右边界不会超出屏幕
    else if (left + bubbleWidth > screenSize.width - 16) {
      left = screenSize.width - bubbleWidth - 16;
    }

    // 如果顶部超出屏幕，就显示在点击位置下方
    if (top < MediaQuery.of(context).padding.top + 16) {
      top = widget.targetOffset.dy + 20; // 下方显示
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                color: Colors.transparent,
              ),
            ),
          ),
          Positioned(
            left: left,
            top: top,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.items,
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
}

class BubbleMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const BubbleMenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          width: 160,
          child: Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF43B883)),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF222244),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
} 