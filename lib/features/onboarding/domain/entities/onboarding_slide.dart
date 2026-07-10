class OnboardingSlide {
  final String title;
  final String body;
  final String illustrationAsset;
  final String? badgeLabel;

  const OnboardingSlide({
    required this.title,
    required this.body,
    required this.illustrationAsset,
    this.badgeLabel,
  });
}
