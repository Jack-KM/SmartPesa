import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/constants/app_strings.dart';
import 'package:smartpesa/shared/services/local_storage_service.dart';
import '../../domain/entities/onboarding_slide.dart';
import '../widgets/profile_setup_slide.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  final GlobalKey<ProfileSetupSlideState> _profileSetupKey = GlobalKey();
  int _currentPage = 0;

  static const _mpesaGreen = Color(0xFF1D9E75);

  final List<OnboardingSlide> _slides = const [
    OnboardingSlide(
      title: AppStrings.slide1Title,
      body: AppStrings.slide1Body,
      illustrationAsset: 'wallet',
      badgeLabel: 'KES',
    ),
    OnboardingSlide(
      title: AppStrings.slide2Title,
      body: AppStrings.slide2Body,
      illustrationAsset: 'group',
    ),
    OnboardingSlide(
      title: AppStrings.slide3Title,
      body: AppStrings.slide3Body,
      illustrationAsset: 'chart',
    ),
  ];

  // Total pages = info slides + profile setup slide
  int get _totalPages => _slides.length + 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLast = _currentPage == _totalPages - 1;
    final isProfileSetup = _currentPage == _slides.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Skip top-right
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 8, right: 8),
                child: TextButton(
                  onPressed: () => _finishOnboarding(context),
                  child: Text(
                    AppStrings.onboardingSkip,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ),
            ),

            // Slides
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemCount: _totalPages,
                itemBuilder: (context, index) {
                  if (index < _slides.length) {
                    return _buildSlide(context, _slides[index]);
                  } else {
                    // Profile setup slide
                    return ProfileSetupSlide(key: _profileSetupKey);
                  }
                },
              ),
            ),

            // Page indicators
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _totalPages,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _currentPage ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _currentPage
                          ? _mpesaGreen
                          : theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),

            // Next / Get Started
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _mpesaGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () async {
                    if (isLast) {
                      await _finishOnboarding(context, isProfileSetup);
                    } else {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                      );
                    }
                  },
                  child: Text(
                    isLast
                        ? AppStrings.onboardingGetStarted
                        : AppStrings.onboardingNext,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlide(BuildContext context, OnboardingSlide slide) {
    final theme = Theme.of(context);

    IconData icon;
    switch (slide.illustrationAsset) {
      case 'group':
        icon = Icons.groups_rounded;
        break;
      case 'chart':
        icon = Icons.bar_chart_rounded;
        break;
      default:
        icon = Icons.account_balance_wallet_rounded;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              color: _mpesaGreen.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 80, color: _mpesaGreen),
          ),
          if (slide.badgeLabel != null) ...[
            const SizedBox(height: 12),
            Chip(
              label: Text(
                slide.badgeLabel!,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _mpesaGreen,
                ),
              ),
              backgroundColor: _mpesaGreen.withValues(alpha: 0.12),
              side: BorderSide.none,
            ),
          ],
          const SizedBox(height: 40),
          Text(
            slide.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            slide.body,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _finishOnboarding(BuildContext context, [bool saveProfile = false]) async {
    // If we're on the profile setup page, save the profile
    if (saveProfile && _profileSetupKey.currentState != null) {
      final profileState = _profileSetupKey.currentState!;
      if (profileState.isValid) {
        await profileState.saveProfile();
      }
    }

    await ref.read(localStorageServiceProvider).setOnboardingComplete();
    if (context.mounted) {
      Navigator.of(context).pushReplacementNamed('/dashboard');
    }
  }
}
