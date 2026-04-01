class OnboardingModel {
  final String title;
  final String description;
  final String imageUrl;
  final int index;

  OnboardingModel({
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.index,
  });

  factory OnboardingModel.fromFirestore(Map<String, dynamic> data) {
    return OnboardingModel(
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['image_url'] ?? '',
      index: data['index'] ?? 0,
    );
  }
}
