import 'package:flutter/material.dart';
import 'dart:math' as math;

// 自定义的圆形展开路由
class CircleRevealRoute<T> extends PageRoute<T> {
  final Widget page;
  final Offset centerOffset;

  CircleRevealRoute({
    required this.page,
    required this.centerOffset,
    super.settings,
  });

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 600);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 400);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) {
    return page;
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    // 获取屏幕尺寸
    final screenSize = MediaQuery.of(context).size;
    // 计算从中心点到覆盖整个屏幕所需的半径
    final maxRadius = math.sqrt(screenSize.width * screenSize.width + screenSize.height * screenSize.height);
    
    // 使用更自然的动画曲线
    final curvedAnimation = CurvedAnimation(
      parent: animation,
      curve: Curves.easeInOutCubic,
    );

    return AnimatedBuilder(
      animation: curvedAnimation,
      builder: (context, _) {
        return ClipPath(
          clipper: CircleRevealClipper(
            center: centerOffset,
            radius: curvedAnimation.value * maxRadius,
          ),
          child: Container(
            width: screenSize.width,
            height: screenSize.height,
            child: child,
          ),
        );
      },
    );
  }
}

// 自定义的圆形展开裁剪器
class CircleRevealClipper extends CustomClipper<Path> {
  final Offset center;
  final double radius;

  CircleRevealClipper({
    required this.center,
    required this.radius,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    path.addOval(Rect.fromCircle(center: center, radius: radius));
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) {
    return true;
  }
} 