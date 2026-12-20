import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'data/zad_repository.dart';
import 'models/zad_models.dart';
import 'screens/admin/admin_panel_screen.dart';
import 'screens/beneficiary/beneficiary_shell.dart';
import 'screens/donor/donor_shell.dart';
import 'screens/shared/auth_screen.dart';
import 'screens/shared/onboarding_screen.dart';
import 'screens/shared/phone_verification_screen.dart';
import 'screens/shared/safety_consent_screen.dart';
import 'screens/shared/splash_screen.dart';
import 'state/app_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final ZadRepository repository = AppConfig.isSupabaseConfigured
      ? SupabaseZadRepository()
      : LocalDemoZadRepository();
  final controller = AppController(repository);
  controller.bootstrap();
  runApp(ZadApp(controller: controller));
}

class ZadApp extends StatelessWidget {
  final AppController controller;
  const ZadApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final locale = Locale(controller.languageCode);
        return MaterialApp(
          title: 'Zaad',
          debugShowCheckedModeBanner: false,
          theme: ZadTheme.buildTheme(),
          locale: locale,
          supportedLocales: const [
            Locale('ar'),
            Locale('tr'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: _resolveHome(),
        );
      },
    );
  }

  Widget _resolveHome() {
    if (!controller.initialized) {
      return const SplashScreen();
    }
    if (controller.isGuest) {
      return BeneficiaryShell(controller: controller);
    }
    if (!controller.onboardingDone && controller.currentUser == null) {
      return OnboardingScreen(controller: controller);
    }
    final user = controller.currentUser;
    if (user == null) {
      return AuthScreen(controller: controller);
    }
    if (!user.phoneVerified && user.role != UserRole.admin) {
      return PhoneVerificationScreen(controller: controller);
    }
    if (!user.safetyAccepted) {
      return SafetyConsentScreen(controller: controller);
    }
    return switch (user.role) {
      UserRole.beneficiary || UserRole.proxy =>
        BeneficiaryShell(controller: controller),
      UserRole.donor => DonorShell(controller: controller),
      UserRole.admin => AdminPanelScreen(controller: controller),
    };
  }
}
