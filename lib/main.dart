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
import 'package:spendsmart/common/widgets/idle_timeout_guard.dart';
import 'package:spendsmart/common/widgets/widget_button.dart';
import 'package:spendsmart/common/widgets/widget_text.dart';
import 'package:spendsmart/views/auth/sign_in/presentation/sign_in_screen.dart';
import 'package:spendsmart/views/auth/sign_up/presentation/complete_profile_screen.dart';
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

final _navigatorKey = GlobalKey<NavigatorState>();

class SpendSmart extends ConsumerWidget {
  const SpendSmart({super.key});

  Future<void> _signOutAfterInactivity(WidgetRef ref) async {
    try {
      await ref.read(authServiceProvider).signOut();
    } finally {
      final navigator = _navigatorKey.currentState;
      if (navigator != null) {
        navigator.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const SignInScreen()),
          (route) => false,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final context = _navigatorKey.currentContext;
          if (context == null) return;

          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => PopScope(
              canPop: false,
              child: AlertDialog(
                title: const Text('Session expired'),
                content: const Text(
                  "You've been automatically logged out due to inactivity.",
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ),
          );
        });
      }
    }
  }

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
            navigatorKey: _navigatorKey,
            title: 'SpendSmart',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeMode: themeMode,
            home: UpgradeAlert(
              child: authState.when(
                data: (user) {
                  if (user != null) {
                    return IdleTimeoutGuard(
                      onTimeout: () => _signOutAfterInactivity(ref),
                      child: const _AuthenticatedRouter(),
                    );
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

/// Routes authenticated users based on required profile data and onboarding.
/// - Missing username or phone → [CompleteProfileScreen]
/// - Completed setup → [NavigationScreen]
/// - Otherwise → [SubscriptionInfoScreen]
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
        final hasCompletedProfile =
            user.username.trim().isNotEmpty &&
            user.phoneNumber.trim().isNotEmpty;
        if (!hasCompletedProfile) {
          return CompleteProfileScreen(
            uid: user.uid,
            prefillUsername: user.username,
          );
        }
        if (user.onboardingCompleted) {
          return const NavigationScreen();
        }
        return const SubscriptionInfoScreen();
      },
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (err, stack) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const WidgetText(
                    text: 'Unable to load your account setup.',
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 16.h),
                  WidgetButton(
                    text: 'Retry',
                    width: 160.w,
                    height: 48.h,
                    onPressed: () => ref.invalidate(userDataProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
