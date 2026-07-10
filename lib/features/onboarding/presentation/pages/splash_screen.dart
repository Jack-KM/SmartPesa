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
  // ── Splash palette (derived from AppColors) ──
  static const Color _splashBg = Color(0xFF0A1A0F); // deep green-black
  static const Color _splashBgMid = Color(0xFF0D2818);
  static const Color _splashBgDeep = Color(0xFF061208);

  // Animation controllers
  late AnimationController _logoController;
  late AnimationController _pulseController;
  late AnimationController _textController;
  late AnimationController _particleController;
  late AnimationController _glowController;
  late AnimationController _orbitController;
  late AnimationController _progressController;
  late AnimationController _shimmerController;

  // Animations
  late Animation<double> _logoScale;
  late Animation<double> _logoRotation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _textOpacity;
  late Animation<double> _textSlide;
  late Animation<double> _glowOpacity;
  late Animation<double> _progressWidth;
  late Animation<double> _shimmerPosition;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _navigateAfterSplash();
  }

  void _initAnimations() {
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1800),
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

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _textController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _textOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _textController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
      ),
    );
    _textSlide = Tween<double>(begin: 50.0, end: 0.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );

    _particleController = AnimationController(
      duration: const Duration(milliseconds: 4000),
      vsync: this,
    )..repeat();

    _glowController = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    )..repeat(reverse: true);
    _glowOpacity = Tween<double>(begin: 0.3, end: 0.8).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    _orbitController = AnimationController(
      duration: const Duration(milliseconds: 6000),
      vsync: this,
    )..repeat();

    _progressController = AnimationController(
      duration: const Duration(milliseconds: 3500),
      vsync: this,
    );
    _progressWidth = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _progressController, curve: Curves.easeInOut),
    );

    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();
    _shimmerPosition = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    // Start animations with delays
    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 800), () {
      _textController.forward();
    });
    Future.delayed(const Duration(milliseconds: 1500), () {
      _progressController.forward();
    });
  }

  /// Navigate to the next route once the splash finishes (~5s total)
  void _navigateAfterSplash() {
    // Progress bar starts at 1500ms and runs for 3500ms → done at 5000ms
    // Add a small buffer so the user sees the full bar before transitioning
    Future.delayed(const Duration(milliseconds: 5200), () {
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
    _glowController.dispose();
    _orbitController.dispose();
    _progressController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_splashBg, _splashBgMid, Color(0xFF0A1F10), _splashBgDeep],
            stops: [0.0, 0.3, 0.7, 1.0],
          ),
        ),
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
                  const SizedBox(height: 60),
                  _buildServiceIcons(),
                  const SizedBox(height: 50),
                  _buildProgressBar(),
                  const SizedBox(height: 20),
                  _buildLoadingText(),
                ],
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 120,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      _splashBg.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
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
            width: 350,
            height: 350,
            child: CustomPaint(
              painter: OrbitPainter(
                animation: _orbitController.value,
                glowOpacity: _glowOpacity.value,
              ),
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
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primary.withValues(alpha: 0.3),
                    AppColors.accent.withValues(alpha: 0.3),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(
                      alpha: 0.4 * _pulseAnimation.value,
                    ),
                    blurRadius: 40 * _pulseAnimation.value,
                    spreadRadius: 5 * _pulseAnimation.value,
                  ),
                  BoxShadow(
                    color: AppColors.accent.withValues(
                      alpha: 0.3 * _pulseAnimation.value,
                    ),
                    blurRadius: 60 * _pulseAnimation.value,
                    spreadRadius: 10 * _pulseAnimation.value,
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
        gradient: RadialGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.6),
            AppColors.accent.withValues(alpha: 0.4),
            _splashBg.withValues(alpha: 0.8),
          ],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.psychology,
            size: 70,
            color: Colors.white.withValues(alpha: 0.9),
          ),
          Positioned(
            top: 20,
            right: 25,
            child: Icon(
              Icons.account_balance_wallet,
              size: 24,
              color: AppColors.success.withValues(alpha: 0.9),
            ),
          ),
          Positioned(
            bottom: 25,
            left: 20,
            child: Icon(
              Icons.currency_exchange,
              size: 22,
              color: AppColors.warning.withValues(alpha: 0.9),
            ),
          ),
          Positioned(
            bottom: 20,
            right: 30,
            child: Icon(
              Icons.phone_android,
              size: 20,
              color: AppColors.primary.withValues(alpha: 0.9),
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
            child: ShaderMask(
              shaderCallback: (bounds) => LinearGradient(
                colors: [
                  AppColors.primary,
                  AppColors.primaryLight,
                  AppColors.accent,
                  AppColors.primary,
                ],
                stops: const [0.0, 0.35, 0.65, 1.0],
              ).createShader(bounds),
              child: const Text(
                AppStrings.appName,
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 8,
                  height: 1.2,
                ),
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
          offset: Offset(0, _textSlide.value + 10),
          child: Opacity(
            opacity: _textOpacity.value * 0.8,
            child: AnimatedBuilder(
              animation: _shimmerController,
              builder: (context, child) {
                return ShaderMask(
                  shaderCallback: (bounds) {
                    return LinearGradient(
                      colors: [
                        const Color(0xFF8899AA),
                        AppColors.primary,
                        const Color(0xFF8899AA),
                      ],
                      stops: [
                        (_shimmerPosition.value - 0.3).clamp(0.0, 1.0),
                        _shimmerPosition.value.clamp(0.0, 1.0),
                        (_shimmerPosition.value + 0.3).clamp(0.0, 1.0),
                      ],
                    ).createShader(bounds);
                  },
                  child: const Text(
                    AppStrings.tagline,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w300,
                      color: Colors.white,
                      letterSpacing: 4,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildServiceIcons() {
    return AnimatedBuilder(
      animation: _textController,
      builder: (context, child) {
        return Opacity(
          opacity: _textOpacity.value,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildServiceChip(
                icon: Icons.account_balance_wallet,
                label: 'M-Pesa',
                color: AppColors.primary,
              ),
              const SizedBox(width: 16),
              _buildServiceChip(
                icon: Icons.payment,
                label: 'Airtel',
                color: AppColors.error,
              ),
              const SizedBox(width: 16),
              _buildServiceChip(
                icon: Icons.psychology,
                label: 'AI',
                color: AppColors.accent,
              ),
              const SizedBox(width: 16),
              _buildServiceChip(
                icon: Icons.security,
                label: 'Secure',
                color: AppColors.warning,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildServiceChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: color.withValues(
                alpha: 0.4 + (0.2 * _pulseAnimation.value),
              ),
              width: 1,
            ),
            color: color.withValues(alpha: 0.1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
            ],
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
          width: 250,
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
                gradient: LinearGradient(
                  colors: [
                    AppColors.primary,
                    AppColors.accent,
                    AppColors.primaryLight,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.5),
                    blurRadius: 8,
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

  Widget _buildLoadingText() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Opacity(
          opacity: 0.4 + (0.3 * _pulseAnimation.value),
          child: const Text(
            'Initializing Smart Systems...',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF8899AA),
              letterSpacing: 3,
              fontWeight: FontWeight.w300,
            ),
          ),
        );
      },
    );
  }
}

// ──────────────────────────────────────────────────
// CUSTOM PAINTERS
// ──────────────────────────────────────────────────

class GridPainter extends CustomPainter {
  final double animation;
  GridPainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.03)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    const spacing = 60.0;
    final offset = (animation * spacing) % spacing;

    for (double x = -spacing + offset; x < size.width + spacing; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (
      double y = -spacing + offset;
      y < size.height + spacing;
      y += spacing
    ) {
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
    50,
    (index) => _Particle(
      x: math.Random().nextDouble(),
      y: math.Random().nextDouble(),
      size: math.Random().nextDouble() * 3 + 1,
      speed: math.Random().nextDouble() * 0.5 + 0.2,
      color: [
        AppColors.primary,
        AppColors.accent,
        AppColors.success,
        AppColors.warning,
        AppColors.primaryLight,
      ][math.Random().nextInt(5)],
    ),
  );

  ParticlePainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    for (final particle in _particles) {
      final y = (particle.y + animation * particle.speed) % 1.0;
      final x =
          particle.x +
          math.sin(animation * math.pi * 2 + particle.y * 10) * 0.02;

      final paint = Paint()
        ..color = particle.color.withValues(
          alpha: 0.3 + (math.sin(animation * math.pi * 2) * 0.2),
        )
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
  final double glowOpacity;

  OrbitPainter({required this.animation, required this.glowOpacity});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    ringPaint.color = AppColors.primary.withValues(alpha: 0.15);
    canvas.drawCircle(center, 140, ringPaint);

    ringPaint.color = AppColors.accent.withValues(alpha: 0.1);
    canvas.drawCircle(center, 160, ringPaint);

    ringPaint.color = AppColors.success.withValues(alpha: 0.08);
    _drawDashedCircle(canvas, center, 175, ringPaint);

    _drawOrbitDot(
      canvas,
      center,
      140,
      animation * math.pi * 2,
      AppColors.primary,
      5,
    );
    _drawOrbitDot(
      canvas,
      center,
      160,
      -animation * math.pi * 2 + math.pi / 3,
      AppColors.accent,
      4,
    );
    _drawOrbitDot(
      canvas,
      center,
      140,
      animation * math.pi * 2 + math.pi,
      AppColors.success,
      3,
    );
    _drawOrbitDot(
      canvas,
      center,
      175,
      -animation * math.pi * 1.5 + math.pi / 2,
      AppColors.warning,
      3.5,
    );

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primary.withValues(alpha: glowOpacity * 0.15),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 120));
    canvas.drawCircle(center, 120, glowPaint);
  }

  void _drawOrbitDot(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    Color color,
    double size,
  ) {
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, size * 3);
    canvas.drawCircle(Offset(x, y), size * 2, glowPaint);

    final paint = Paint()..color = color;
    canvas.drawCircle(Offset(x, y), size, paint);
  }

  void _drawDashedCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    const dashCount = 36;
    const dashAngle = (math.pi * 2) / dashCount;
    for (int i = 0; i < dashCount; i++) {
      final startAngle = i * dashAngle;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        dashAngle * 0.5,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(OrbitPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.glowOpacity != glowOpacity;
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
