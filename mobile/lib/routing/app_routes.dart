import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/ui/auth/widgets/login_screen.dart';
import 'package:ukm_hub/ui/auth/widgets/register_screen.dart';
import 'package:ukm_hub/ui/auth/widgets/splash_screen.dart';
import 'package:ukm_hub/domain/models/post.dart';
import 'package:ukm_hub/domain/models/ukm.dart' as modul1;
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/feed_screen.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/notification_screen.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/ukm_detail_screen.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/widgets/ukm_post_detail_screen.dart';
import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/ui/core/themes/oprec_theme.dart';
import 'package:ukm_hub/ui/oprec/widgets/my_registrations_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_detail_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/registration_detail_screen.dart';
import 'package:ukm_hub/domain/models/legacy_ukm.dart';
import 'package:ukm_hub/ui/home/widgets/catatan_form_screen.dart';
import 'package:ukm_hub/ui/home/widgets/detail_screen.dart';
import 'package:ukm_hub/ui/home/widgets/home_screen.dart';
import 'package:ukm_hub/ui/core/widgets/not_found_screen.dart';
import 'package:ukm_hub/ui/post_detail/widgets/post_detail_screen.dart';
import 'package:ukm_hub/ui/profile/widgets/profile_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String detail = '/detail';
  static const String catatanForm = '/catatan-form';
  static const String postDetail = '/post-detail';
  static const String profile = '/profile';

  // Modul 1: Direktori, Feed, dan Notifikasi UKM.
  static const String oprecDetail = '/oprec-detail';
  static const String ukmDetail = '/ukm-detail';
  static const String feed = '/feed';
  static const String notifications = '/notifications';
  static const String ukmPostDetail = '/ukm-post-detail';

  // Modul 3: Pendaftaran Saya. registrationDetail menerima id pendaftaran
  // (String), supaya notifikasi cukup membawa registration_id.
  static const String myRegistrations = '/my-registrations';
  static const String registrationDetail = '/registration-detail';

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute<void>(
          builder: (_) => const SplashScreen(),
          settings: settings,
        );
      case login:
        return MaterialPageRoute<void>(
          builder: (_) => const LoginScreen(),
          settings: settings,
        );
      case register:
        return MaterialPageRoute<void>(
          builder: (_) => const RegisterScreen(),
          settings: settings,
        );
      case home:
        final initialTab = settings.arguments is int ? settings.arguments as int : 0;
        return MaterialPageRoute<void>(
          builder: (_) => HomeScreen(initialTabIndex: initialTab),
          settings: settings,
        );
      case detail:
        final args = settings.arguments;
        if (args is Ukm) {
          return MaterialPageRoute<void>(
            builder: (_) => DetailScreen(item: args),
            settings: settings,
          );
        }
        return null; // data salah/kosong -> halaman 404
      case catatanForm:
        return MaterialPageRoute<String>(
          builder: (_) => const CatatanFormScreen(),
          settings: settings,
        );
      case oprecDetail:
        final args = settings.arguments;
        if (args is OprecPost) {
          return MaterialPageRoute<void>(
            builder: (_) => Consumer(
              builder: (context, ref, _) => Theme(
                data: buildOprecTheme(),
                child: OprecDetailScreen(
                  post: args,
                  repository: ref.read(oprecRepositoryProvider),
                ),
              ),
            ),
            settings: settings,
          );
        }
        return null;
      case myRegistrations:
        return MaterialPageRoute<void>(
          builder: (_) => Theme(
            data: buildOprecTheme(),
            child: const MyRegistrationsScreen(),
          ),
          settings: settings,
        );
      case registrationDetail:
        final args = settings.arguments;
        if (args is String && args.isNotEmpty) {
          return MaterialPageRoute<void>(
            builder: (_) => Theme(
              data: buildOprecTheme(),
              child: RegistrationDetailScreen(registrationId: args),
            ),
            settings: settings,
          );
        }
        return null;
      case postDetail:
        return MaterialPageRoute<void>(
          builder: (_) => const PostDetailScreen(),
          settings: settings,
        );
      case profile:
        final args = settings.arguments;
        final isCurrentUser = args is bool ? args : true;
        return MaterialPageRoute<void>(
          builder: (_) => ProfileScreen(isCurrentUser: isCurrentUser),
          settings: settings,
        );
      // ── Modul 1: Direktori & Feed UKM ──────────────────────────────────────
      case ukmDetail:
        final args = settings.arguments;
        if (args is modul1.Ukm) {
          return MaterialPageRoute<void>(
            builder: (_) => UkmDetailScreen(ukm: args),
            settings: settings,
          );
        }
        return null;
      case ukmPostDetail:
        final args = settings.arguments;
        if (args is Post) {
          return MaterialPageRoute<void>(
            builder: (_) => UkmPostDetailScreen(post: args),
            settings: settings,
          );
        }
        return null;
      case feed:
        return MaterialPageRoute<void>(
          builder: (_) => const FeedScreen(),
          settings: settings,
        );
      case notifications:
        return MaterialPageRoute<void>(
          builder: (_) => const NotificationScreen(),
          settings: settings,
        );
      default:
        return null; // route tidak terdaftar -> halaman 404
    }
  }

  static Route<dynamic> onUnknownRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      builder: (_) => NotFoundScreen(routeName: settings.name),
      settings: settings,
    );
  }
}
