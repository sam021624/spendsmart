import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:spendsmart/common/constants/app_colors.dart';
import 'package:spendsmart/common/constants/app_sizes.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/helper/navigation_extension.dart';
import 'package:spendsmart/models/onboarding_model.dart';
import 'package:spendsmart/providers/onboarding_provider.dart';
import 'package:spendsmart/views/auth/sign_in/presentation/sign_in_screen.dart';
import 'package:spendsmart/views/onboarding/widgets/carousel_item.dart';

class OnboardingView extends ConsumerWidget {
  const OnboardingView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slidesAsync = ref.watch(onboardingSlidesProvider);

    return Scaffold(
      body: slidesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (slides) {
          if (slides.isEmpty) {
            return const Center(child: Text("No slides found"));
          }

          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSizes.defaultPaddingh,
                  vertical: AppSizes.defaultPaddingw,
                ),
                child: Column(
                  children: [
                    _buildCarouselImage(context, ref, slides),
                    SizedBox(height: 8.h),
                    _buildIndicator(context, ref, slides.length),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      floatingActionButton: _buildButton(context),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildCarouselImage(
    BuildContext context,
    WidgetRef ref,
    List<OnboardingModel> slides,
  ) {
    return CarouselSlider.builder(
      itemCount: slides.length,
      itemBuilder: (context, index, realIdx) {
        final slide = slides[index];
        return CarouselItem(
          image: slide.imageUrl,
          title: slide.title,
          description: slide.description,
        );
      },
      options: CarouselOptions(
        height: 260.h,
        viewportFraction: 1.0,
        autoPlay: true,
        onPageChanged: (index, reason) {
          ref.read(onboardingIndexProvider.notifier).state = index;
        },
      ),
    );
  }

  Widget _buildIndicator(BuildContext context, WidgetRef ref, int slideCount) {
    final activeIndex = ref.watch(onboardingIndexProvider);

    return AnimatedSmoothIndicator(
      activeIndex: activeIndex,
      count: slideCount,
      effect: WormEffect(
        dotWidth: 8,
        dotHeight: 8,
        dotColor: AppColors.primary.withAlpha(50),
        activeDotColor: AppColors.primary,
      ),
    );
  }

  Widget _buildButton(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSizes.defaultPaddingh),
      child: WidgetButton(
        text: 'Get Started',
        onPressed: () => context.navigateTo(const SignInScreen()),
      ),
    );
  }
}
