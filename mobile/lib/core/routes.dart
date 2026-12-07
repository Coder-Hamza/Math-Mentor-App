import 'package:flutter/material.dart';

import '../models/topic.dart';
import '../models/unit.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/verify_email_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/practice/practice_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/topic/topic_detail_screen.dart';
import '../screens/tutor/tutor_screen.dart';
import '../screens/unit/unit_detail_screen.dart';

class Routes {
  Routes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String verifyEmail = '/verify-email';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';
  static const String unit = '/unit';
  static const String topic = '/topic';
  static const String tutor = '/tutor';
  static const String practice = '/practice';
}

class VerifyEmailRouteArgs {
  const VerifyEmailRouteArgs({
    required this.email,
    this.resendAfterSeconds = 60,
  });

  final String email;
  final int resendAfterSeconds;
}

class TopicRouteArgs {
  const TopicRouteArgs({required this.topic, required this.unit});

  final Topic topic;
  final Unit unit;
}

class TutorRouteArgs {
  const TutorRouteArgs({
    required this.topic,
    required this.unit,
    this.initialQuestion,
  });

  final Topic topic;
  final Unit unit;
  final String? initialQuestion;
}

class PracticeRouteArgs {
  const PracticeRouteArgs({this.unitId, this.unitNumber});

  /// Practise one unit only; null = all units.
  final int? unitId;

  /// Shown in the title ("Practice: Unit 6") in the app language.
  final int? unitNumber;
}

Route<dynamic> onGenerateRoute(RouteSettings settings) {
  final Object? args = settings.arguments;
  final Widget page = switch (settings.name) {
    Routes.splash => const SplashScreen(),
    Routes.login => const LoginScreen(),
    Routes.register => const RegisterScreen(),
    Routes.verifyEmail when args is VerifyEmailRouteArgs => VerifyEmailScreen(
      email: args.email,
      resendAfterSeconds: args.resendAfterSeconds,
    ),
    Routes.forgotPassword => ForgotPasswordScreen(
      initialEmail: args is String ? args : '',
    ),
    Routes.home => const HomeScreen(),
    Routes.unit when args is Unit => UnitDetailScreen(unit: args),
    Routes.topic when args is TopicRouteArgs => TopicDetailScreen(
      topic: args.topic,
      unit: args.unit,
    ),
    Routes.tutor when args is TutorRouteArgs => TutorScreen(
      topic: args.topic,
      unit: args.unit,
      initialQuestion: args.initialQuestion,
    ),
    Routes.practice when args is PracticeRouteArgs => PracticeScreen(
      unitId: args.unitId,
      unitNumber: args.unitNumber,
    ),
    _ => const SplashScreen(),
  };
  return MaterialPageRoute<void>(builder: (_) => page, settings: settings);
}
