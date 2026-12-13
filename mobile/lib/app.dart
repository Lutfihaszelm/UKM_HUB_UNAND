import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/data/services/api_client.dart';
import 'package:ukm_hub/data/services/notification_polling_service.dart';
import 'package:ukm_hub/data/services/push_service.dart';
import 'package:ukm_hub/routing/app_routes.dart';
import 'package:ukm_hub/ui/auth/view_models/auth_controller.dart';
import 'package:ukm_hub/ui/core/themes/app_theme.dart';
import 'package:ukm_hub/ui/jelajahi_ukm/view_models/notification_provider.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

class UkmHubApp extends ConsumerStatefulWidget {
  const UkmHubApp({super.key});

  @override
  ConsumerState<UkmHubApp> createState() => _UkmHubAppState();
}

class _UkmHubAppState extends ConsumerState<UkmHubApp> {
  @override
  void initState() {
    super.initState();
    final polling = NotificationPollingService.instance;
    polling.navigatorKey = appNavigatorKey;
    polling.onNotificationsUpdated = () {
      if (mounted) {
        ref.invalidate(notificationListProvider);
      }
    };

    AuthController.onSessionStarted = () async {
      await polling.start();
      unawaited(PushService.instance.start()); // tidak menahan proses login
    };
    AuthController.onSessionEnded = () async {
      await PushService.instance.stop();
      await polling.stop();
    };

    // Token ditolak server (mis. JWT lewat 7 hari): keluar dan kembali ke Login.
    ApiClient.onSessionExpired = (message) async {
      if (!mounted) return;
      await ref.read(authControllerProvider.notifier).logout();
      appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
        AppRoutes.login,
        (_) => false,
      );
      appMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(message)),
      );
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      scaffoldMessengerKey: appMessengerKey,
      title: 'UKM Hub Unand',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.splash,
      onGenerateRoute: AppRoutes.onGenerateRoute,
      onUnknownRoute: AppRoutes.onUnknownRoute,
    );
  }
}
