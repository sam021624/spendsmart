import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:toastification/toastification.dart';
import 'package:upgrader/upgrader.dart';
import 'package:spendsmart/app/themes/app_theme.dart';
import 'package:spendsmart/firebase_options.dart';
import 'package:spendsmart/providers/theme_provider.dart';
import 'package:spendsmart/services/notification_service.dart';
import 'package:spendsmart/views/onboarding/onboarding_screen.dart';
import 'package:spendsmart/views/home/navigation_screen.dart';
import 'package:spendsmart/views/onboarding/subscription_info_screen.dart';
import 'package:spendsmart/providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await dotenv.load(fileName: ".env");
  await NotificationService.init();
  runApp(const ProviderScope(child: SpendSmart()));
}

class SpendSmart extends ConsumerWidget {
  const SpendSmart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final themeMode = ref.watch(themeProvider);

    return ScreenUtilInit(
      designSize: const Size(360, 619),
      minTextAdapt: true,
      builder: (context, child) {
        return ToastificationWrapper(
          child: MaterialApp(
            title: 'SpendSmart',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeMode: themeMode,
            home: UpgradeAlert(
              child: authState.when(
                data: (user) {
                  if (user != null) {
                    return const _AuthenticatedRouter();
                  }
                  return const OnboardingScreen();
                },
                loading: () => const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
                error: (err, stack) => const OnboardingScreen(),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Routes authenticated users based on their onboarding status.
/// - If [onboardingCompleted] is true → [NavigationScreen] (Dashboard)
/// - If [onboardingCompleted] is false → [SubscriptionInfoScreen] (onboarding flow)
class _AuthenticatedRouter extends ConsumerWidget {
  const _AuthenticatedRouter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(userDataProvider);

    return userAsync.when(
      data: (user) {
        if (user == null) {
          // User document not yet created (e.g., mid sign-up)
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (user.onboardingCompleted) {
          return const NavigationScreen();
        }
        return const SubscriptionInfoScreen();
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => const NavigationScreen(),
    );
  }
}
