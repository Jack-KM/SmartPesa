import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/features/home/providers/home_providers.dart';

class HeaderWidget extends ConsumerStatefulWidget {
  const HeaderWidget({super.key});

  @override
  ConsumerState<HeaderWidget> createState() => _HeaderWidgetState();
}

class _HeaderWidgetState extends ConsumerState<HeaderWidget>
    with TickerProviderStateMixin, WidgetsBindingObserver, RouteAware {
  // Animation controllers
  late AnimationController _entranceController;
  late AnimationController _iconPulseController;
  late AnimationController _iconBounceController;
  late AnimationController _iconFloatController;
  late AnimationController _bulbGrowController;
  late AnimationController _emojiController;
  late AnimationController _shimmerController;
  late AnimationController _glowBurstController;

  // Entrance animations
  late Animation<double> _greetingFade;
  late Animation<double> _greetingSlide;
  late Animation<double> _tipCardFade;
  late Animation<double> _tipCardSlide;
  late Animation<double> _tipCardScale;

  // Icon animations
  late Animation<double> _iconPulse;
  late Animation<double> _iconFloat;
  late Animation<double> _iconFloatRotation;
  late Animation<double> _bulbGrow;
  late Animation<double> _iconBounceScale;
  late Animation<double> _iconBounceRotation;
  late Animation<double> _glowBurst;
  late Animation<double> _shimmerPosition;

  // Emoji animations
  late Animation<double> _emojiScale;
  late Animation<double> _emojiRotation;
  late Animation<double> _emojiDriftX;
  late Animation<double> _emojiDriftY;

  // Track route state for re-entry animation
  final bool _wasActive = true;
  Route<dynamic>? _currentRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initAnimations();
    _runEntranceAnimations();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe to route changes to detect when user comes back
    final route = ModalRoute.of(context);
    if (route != null && route != _currentRoute) {
      _currentRoute = route;
      // Try to subscribe to route observer if available
      final observer = _findRouteObserver(context);
      if (observer != null) {
        observer.subscribe(this, route);
      }
    }
  }

  RouteObserver<ModalRoute<dynamic>>? _findRouteObserver(BuildContext context) {
    try {
      // Look for a RouteObserver in the navigator
      return Navigator.of(context).widget.observers
          .whereType<RouteObserver<ModalRoute<dynamic>>>()
          .firstOrNull;
    } catch (_) {
      return null;
    }
  }

  void _initAnimations() {
    // ── Entrance animations ──
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _greetingFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOut),
    );
    _greetingSlide = Tween<double>(begin: -24.0, end: 0.0).animate(
      CurvedAnimation(parent: _entranceController, curve: Curves.easeOutCubic),
    );
    _tipCardFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
      ),
    );
    _tipCardSlide = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.25, 0.85, curve: Curves.easeOutCubic),
      ),
    );
    _tipCardScale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.25, 0.85, curve: Curves.easeOutBack),
      ),
    );

    // ── Icon continuous pulse ──
    _iconPulseController = AnimationController(
      duration: const Duration(milliseconds: 2400),
      vsync: this,
    )..repeat(reverse: true);

    _iconPulse = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _iconPulseController, curve: Curves.easeInOut),
    );

    // ── Icon continuous float (slow, gentle) ──
    _iconFloatController = AnimationController(
      duration: const Duration(milliseconds: 4000),
      vsync: this,
    )..repeat(reverse: true);

    _iconFloat = Tween<double>(begin: -2.5, end: 2.5).animate(
      CurvedAnimation(parent: _iconFloatController, curve: Curves.easeInOut),
    );

    _iconFloatRotation = Tween<double>(begin: -0.08, end: 0.08).animate(
      CurvedAnimation(parent: _iconFloatController, curve: Curves.easeInOut),
    );

    // ── Lightbulb grow/breathe (continuous scale breathing) ──
    _bulbGrowController = AnimationController(
      duration: const Duration(milliseconds: 2800),
      vsync: this,
    )..repeat(reverse: true);

    _bulbGrow = Tween<double>(begin: 0.88, end: 1.14).animate(
      CurvedAnimation(parent: _bulbGrowController, curve: Curves.easeInOut),
    );

    // ── Greeting emoji animation (continuous, subtle) ──
    _emojiController = AnimationController(
      duration: const Duration(milliseconds: 3500),
      vsync: this,
    )..repeat(reverse: true);

    _emojiScale = Tween<double>(begin: 0.9, end: 1.12).animate(
      CurvedAnimation(parent: _emojiController, curve: Curves.easeInOut),
    );

    _emojiRotation = Tween<double>(begin: -0.2, end: 0.2).animate(
      CurvedAnimation(parent: _emojiController, curve: Curves.easeInOut),
    );

    _emojiDriftX = Tween<double>(begin: -3.0, end: 3.0).animate(
      CurvedAnimation(parent: _emojiController, curve: Curves.easeInOut),
    );

    _emojiDriftY = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _emojiController, curve: Curves.easeInOut),
    );

    // ── Icon bounce (triggered on page visit) ──
    _iconBounceController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _iconBounceScale =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 25),
          TweenSequenceItem(tween: Tween(begin: 1.35, end: 0.9), weight: 25),
          TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.1), weight: 25),
          TweenSequenceItem(tween: Tween(begin: 1.1, end: 1.0), weight: 25),
        ]).animate(
          CurvedAnimation(
            parent: _iconBounceController,
            curve: Curves.easeInOut,
          ),
        );

    _iconBounceRotation =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.3), weight: 20),
          TweenSequenceItem(tween: Tween(begin: 0.3, end: -0.25), weight: 30),
          TweenSequenceItem(tween: Tween(begin: -0.25, end: 0.15), weight: 25),
          TweenSequenceItem(tween: Tween(begin: 0.15, end: 0.0), weight: 25),
        ]).animate(
          CurvedAnimation(
            parent: _iconBounceController,
            curve: Curves.easeInOut,
          ),
        );

    // ── Glow burst (triggered with bounce) ──
    _glowBurstController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _glowBurst =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 40),
          TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 60),
        ]).animate(
          CurvedAnimation(parent: _glowBurstController, curve: Curves.easeOut),
        );

    // ── Shimmer ──
    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 3500),
      vsync: this,
    )..repeat();

    _shimmerPosition = Tween<double>(begin: -0.5, end: 1.5).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOutSine),
    );
  }

  void _runEntranceAnimations() {
    _entranceController.reset();
    _entranceController.forward();

    // Trigger the icon bounce with a slight delay
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) _triggerIconBounce();
    });
  }

  void _triggerIconBounce() {
    _iconBounceController.reset();
    _glowBurstController.reset();
    _iconBounceController.forward();
    _glowBurstController.forward();
  }

  // ── Route awareness callbacks ──

  @override
  void didPopNext() {
    // User came back to this page from a pushed route
    _onPageReturned();
  }

  @override
  void didPush() {
    // This route was just pushed
    _onPageReturned();
  }

  void _onPageReturned() {
    if (mounted) {
      _runEntranceAnimations();
    }
  }

  // ── App lifecycle (foreground/background) ──

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isRouteActive()) {
      _onPageReturned();
    }
  }

  bool _isRouteActive() {
    if (!mounted) return false;
    final route = ModalRoute.of(context);
    return route?.isCurrent ?? false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    try {
      final observer = _findRouteObserver(context);
      observer?.unsubscribe(this);
    } catch (_) {}
    _entranceController.dispose();
    _iconPulseController.dispose();
    _iconBounceController.dispose();
    _iconFloatController.dispose();
    _bulbGrowController.dispose();
    _emojiController.dispose();
    _shimmerController.dispose();
    _glowBurstController.dispose();
    super.dispose();
  }

  ({String greeting, String emoji}) _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) {
      return (greeting: 'Good morning', emoji: '☀️');
    } else if (hour < 17) {
      return (greeting: 'Good afternoon', emoji: '⛅');
    } else {
      return (greeting: 'Good evening', emoji: '🌙');
    }
  }

  @override
  Widget build(BuildContext context) {
    final userName = ref.watch(userNameProvider);
    final dailyTip = ref.watch(dailyTipProvider);
    final theme = Theme.of(context);
    final greetingData = _getGreeting();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildGreeting(theme, greetingData, userName),
        const SizedBox(height: 16),
        _buildTipCard(theme, dailyTip),
      ],
    );
  }

  // ──────────────────────────────────────────────────
  // GREETING
  // ──────────────────────────────────────────────────

  Widget _buildGreeting(
    ThemeData theme,
    ({String greeting, String emoji}) greetingData,
    String userName,
  ) {
    return AnimatedBuilder(
      animation: Listenable.merge([_entranceController, _emojiController]),
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _greetingSlide.value),
          child: Opacity(
            opacity: _greetingFade.value,
            child: Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${greetingData.greeting}, ',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextSpan(
                          text: userName,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildAnimatedEmoji(greetingData.emoji),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Builds the greeting emoji with unique motion per type:
  /// ☀️ Sun  → slow rotation + grow
  /// 🌙 Moon → gentle sway/rock + grow
  /// ⛅ Cloud → horizontal drift + subtle vertical bob + grow
  Widget _buildAnimatedEmoji(String emoji) {
    final scale = _emojiScale.value;

    switch (emoji) {
      case '☀️':
        // Sun: slow spin + grow
        return Transform.rotate(
          angle: _emojiRotation.value * math.pi, // wider rotation for sun
          child: Transform.scale(
            scale: scale,
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
        );

      case '🌙':
        // Moon: gentle rocking sway + vertical bob + grow
        return Transform.translate(
          offset: Offset(_emojiDriftX.value * 0.5, _emojiDriftY.value),
          child: Transform.rotate(
            angle: _emojiRotation.value * 0.6, // gentle tilt
            child: Transform.scale(
              scale: scale,
              child: Text(emoji, style: const TextStyle(fontSize: 26)),
            ),
          ),
        );

      default:
        // Cloud (⛅) or anything else: horizontal drift + grow
        return Transform.translate(
          offset: Offset(_emojiDriftX.value, _emojiDriftY.value * 0.3),
          child: Transform.scale(
            scale: scale,
            child: Text(emoji, style: const TextStyle(fontSize: 26)),
          ),
        );
    }
  }

  // ──────────────────────────────────────────────────
  // TIP CARD
  // ──────────────────────────────────────────────────

  Widget _buildTipCard(ThemeData theme, dynamic dailyTip) {
    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _tipCardSlide.value),
          child: Transform.scale(
            scale: _tipCardScale.value,
            child: Opacity(
              opacity: _tipCardFade.value,
              child: _buildTipCardContent(theme, dailyTip),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTipCardContent(ThemeData theme, dynamic dailyTip) {
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isDark
            ? const Color(0xFF111111) // Slightly elevated above AMOLED black
            : theme.colorScheme.surface.withValues(alpha: 0.7),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: isDark ? 0.3 : 0.15),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAnimatedIcon(theme, isDark),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DAILY TIP',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.secondary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                _buildTipText(theme, dailyTip.tip),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // ANIMATED ICON (bounces on every page visit + continuous pulse)
  // ──────────────────────────────────────────────────

  Widget _buildAnimatedIcon(ThemeData theme, bool isDark) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _iconPulseController,
        _iconFloatController,
        _bulbGrowController,
        _iconBounceController,
        _glowBurstController,
      ]),
      builder: (context, child) {
        final accentColor = theme.colorScheme.secondary;
        final pulseOpacity = isDark
            ? 0.08 + (0.12 * _iconPulse.value)
            : 0.06 + (0.1 * _iconPulse.value);
        final burstRadius = 18.0 + (22.0 * _glowBurst.value);
        final burstOpacity = isDark
            ? 0.2 + (0.45 * _glowBurst.value)
            : 0.1 + (0.3 * _glowBurst.value);

        // Grow scale combined with bounce for a "breathing" lightbulb
        final growScale = _bulbGrow.value * _iconBounceScale.value;

        // Glow intensity tied to grow — brighter when "full"
        final growGlow = (_bulbGrow.value - 0.88) / 0.26; // 0.0 to 1.0

        return Transform.translate(
          // Gentle vertical float
          offset: Offset(0, _iconFloat.value),
          child: Transform.rotate(
            // Combine gentle tilt with bounce rotation
            angle: _iconFloatRotation.value + _iconBounceRotation.value,
            child: Transform.scale(
              scale: growScale,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentColor.withValues(alpha: pulseOpacity),
                  boxShadow: [
                    // Continuous pulse glow — intensifies with grow
                    BoxShadow(
                      color: accentColor.withValues(
                        alpha: (isDark ? 0.15 : 0.1) +
                            ((isDark ? 0.25 : 0.15) * growGlow),
                      ),
                      blurRadius: 8 + (14 * growGlow),
                      spreadRadius: 1 + (2 * growGlow),
                    ),
                    // Inner warm glow when "lit up"
                    if (growGlow > 0.4)
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.12 * growGlow),
                        blurRadius: 24 * growGlow,
                        spreadRadius: -2,
                      ),
                    // Burst glow on page visit
                    if (_glowBurst.value > 0.01)
                      BoxShadow(
                        color: accentColor.withValues(alpha: burstOpacity),
                        blurRadius: burstRadius,
                        spreadRadius: 3 * _glowBurst.value,
                      ),
                  ],
                ),
                child: Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 22,
                  color: accentColor.withValues(alpha: 0.55 + (0.45 * growGlow)),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────
  // TIP TEXT WITH SHIMMER
  // ──────────────────────────────────────────────────

  Widget _buildTipText(ThemeData theme, String text) {
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        final baseColor = theme.colorScheme.onSurfaceVariant;
        final highlightColor = theme.colorScheme.onSurface;

        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              colors: [baseColor, highlightColor, baseColor],
              stops: [
                (_shimmerPosition.value - 0.3).clamp(0.0, 1.0),
                _shimmerPosition.value.clamp(0.0, 1.0),
                (_shimmerPosition.value + 0.3).clamp(0.0, 1.0),
              ],
            ).createShader(bounds);
          },
          child: Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        );
      },
    );
  }
}
