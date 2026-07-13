import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/core/constants/app_strings.dart';

class SplashScreen extends StatefulWidget {
  final String nextRoute;

  const SplashScreen({super.key, required this.nextRoute});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  // Solid dark background (no gradient)
  static const Color _splashBg = Color(0xFF0A1A0F);

  // Animation controllers
  late AnimationController _logoController;
  late AnimationController _pulseController;
  late AnimationController _textController;
  late AnimationController _particleController;
  late AnimationController _orbitController;
  late AnimationController _progressController;

  // Animations
  late Animation<double> _logoScale;
  late Animation<double> _logoRotation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _textOpacity;
  late Animation<double> _textSlide;
  late Animation<double> _progressWidth;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _navigateAfterSplash();
  }

  void _initAnimations() {
    // Logo: fast elastic entrance (800ms)
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _logoScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.elasticOut),
    );
    _logoRotation = Tween<double>(begin: -math.pi, end: 0.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
      ),
    );

    // Pulse: continuous but subtle
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Text: quick fade + slide (500ms, starts at 400ms)
    _textController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOut),
    );
    _textSlide = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );

    // Particles: continuous background effect
    _particleController = AnimationController(
      duration: const Duration(milliseconds: 3000),
      vsync: this,
    )..repeat();

    // Orbit: continuous rotation
    _orbitController = AnimationController(
      duration: const Duration(milliseconds: 4000),
      vsync: this,
    )..repeat();

    // Progress: fast fill (1200ms, starts at 600ms)
    _progressController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _progressWidth = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _progressController, curve: Curves.easeOutCubic),
    );

    // Start animations with minimal delays
    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _textController.forward();
    });
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) _progressController.forward();
    });
  }

  /// Navigate quickly — total splash time ~2 seconds
  void _navigateAfterSplash() {
    // Logo (800ms) + text delay (400ms) + progress (1200ms) = ~2s
    // Add small buffer for smooth transition
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(widget.nextRoute);
    });
  }

  @override
  void dispose() {
    _logoController.dispose();
    _pulseController.dispose();
    _textController.dispose();
    _particleController.dispose();
    _orbitController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: _splashBg, // Solid color, no gradient
        child: Stack(
          children: [
            _buildBackgroundGrid(),
            _buildParticles(),
            _buildOrbitRings(),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildLogoSection(),
                  const SizedBox(height: 40),
                  _buildAppName(),
                  const SizedBox(height: 12),
                  _buildTagline(),
                  const SizedBox(height: 50),
                  _buildProgressBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackgroundGrid() {
    return AnimatedBuilder(
      animation: _particleController,
      builder: (context, child) {
        return CustomPaint(
          size: MediaQuery.of(context).size,
          painter: GridPainter(animation: _particleController.value),
        );
      },
    );
  }

  Widget _buildParticles() {
    return AnimatedBuilder(
      animation: _particleController,
      builder: (context, child) {
        return CustomPaint(
          size: MediaQuery.of(context).size,
          painter: ParticlePainter(animation: _particleController.value),
        );
      },
    );
  }

  Widget _buildOrbitRings() {
    return Center(
      child: AnimatedBuilder(
        animation: _orbitController,
        builder: (context, child) {
          return SizedBox(
            width: 320,
            height: 320,
            child: CustomPaint(
              painter: OrbitPainter(animation: _orbitController.value),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLogoSection() {
    return AnimatedBuilder(
      animation: Listenable.merge([_logoController, _pulseController]),
      builder: (context, child) {
        return Transform.scale(
          scale: _logoScale.value,
          child: Transform.rotate(
            angle: _logoRotation.value,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.15),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(
                      alpha: 0.4 * _pulseAnimation.value,
                    ),
                    blurRadius: 30 * _pulseAnimation.value,
                    spreadRadius: 3 * _pulseAnimation.value,
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/smart_pesa_logo.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return _buildFallbackLogo();
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFallbackLogo() {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withValues(alpha: 0.2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.psychology,
              size: 60, color: Colors.white.withValues(alpha: 0.9)),
          Positioned(
            top: 20,
            right: 25,
            child: Icon(
              Icons.account_balance_wallet,
              size: 20,
              color: AppColors.success.withValues(alpha: 0.9),
            ),
          ),
          Positioned(
            bottom: 25,
            left: 20,
            child: Icon(
              Icons.currency_exchange,
              size: 18,
              color: AppColors.warning.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppName() {
    return AnimatedBuilder(
      animation: _textController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _textSlide.value),
          child: Opacity(
            opacity: _textOpacity.value,
            child: Text(
              AppStrings.appName,
              style: TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
                letterSpacing: 6,
                height: 1.2,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTagline() {
    return AnimatedBuilder(
      animation: _textController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _textSlide.value + 8),
          child: Opacity(
            opacity: _textOpacity.value * 0.7,
            child: Text(
              AppStrings.tagline,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w300,
                color: Colors.white70,
                letterSpacing: 3,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressBar() {
    return AnimatedBuilder(
      animation: _progressController,
      builder: (context, child) {
        return Container(
          width: 200,
          height: 3,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: Colors.white.withValues(alpha: 0.1),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: _progressWidth.value,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: AppColors.primary,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.5),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ──────────────────────────────────────────────────
// CUSTOM PAINTERS (simplified for performance)
// ──────────────────────────────────────────────────

class GridPainter extends CustomPainter {
  final double animation;
  GridPainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.02)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    const spacing = 80.0;
    final offset = (animation * spacing) % spacing;

    for (double x = -spacing + offset; x < size.width + spacing; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = -spacing + offset; y < size.height + spacing; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(GridPainter oldDelegate) =>
      oldDelegate.animation != animation;
}

class ParticlePainter extends CustomPainter {
  final double animation;
  static final List<_Particle> _particles = List.generate(
    30, // Reduced from 50 for performance
    (index) => _Particle(
      x: math.Random().nextDouble(),
      y: math.Random().nextDouble(),
      size: math.Random().nextDouble() * 2 + 1,
      speed: math.Random().nextDouble() * 0.4 + 0.2,
      color: [
        AppColors.primary,
        AppColors.accent,
        AppColors.success,
      ][math.Random().nextInt(3)],
    ),
  );

  ParticlePainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    for (final particle in _particles) {
      final y = (particle.y + animation * particle.speed) % 1.0;
      final x = particle.x +
          math.sin(animation * math.pi * 2 + particle.y * 10) * 0.02;

      final paint = Paint()
        ..color = particle.color.withValues(alpha: 0.25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, particle.size);

      canvas.drawCircle(
        Offset(x * size.width, y * size.height),
        particle.size,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) =>
      oldDelegate.animation != animation;
}

class OrbitPainter extends CustomPainter {
  final double animation;

  OrbitPainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Single orbit ring with dots
    ringPaint.color = AppColors.primary.withValues(alpha: 0.12);
    canvas.drawCircle(center, 130, ringPaint);

    // Two orbiting dots
    _drawOrbitDot(
        canvas, center, 130, animation * math.pi * 2, AppColors.primary, 4);
    _drawOrbitDot(canvas, center, 130,
        animation * math.pi * 2 + math.pi, AppColors.accent, 3);
  }

  void _drawOrbitDot(Canvas canvas, Offset center, double radius,
      double angle, Color color, double size) {
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 2);
    canvas.drawCircle(Offset(x, y), size * 1.5, glowPaint);

    final paint = Paint()..color = color;
    canvas.drawCircle(Offset(x, y), size, paint);
  }

  @override
  bool shouldRepaint(OrbitPainter oldDelegate) =>
      oldDelegate.animation != animation;
}

class _Particle {
  final double x, y, size, speed;
  final Color color;
  _Particle({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.color,
  });
}
