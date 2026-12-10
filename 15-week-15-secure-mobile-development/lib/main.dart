import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/monitoring/secure_logger.dart';
import 'core/monitoring/telemetry_service.dart';
import 'features/ai_assistant/presentation/pages/chat_screen.dart';
import 'features/announcements/presentation/pages/announcement_page.dart';
import 'features/announcements/presentation/pages/home_page.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/monitoring/presentation/pages/telemetry_monitor_page.dart';
import 'messaging/push_service.dart';
import 'routes.dart';

/// Wires global Flutter & platform dispatcher error handlers to [TelemetryService]
/// (Crashlytics-compatible integration point for Week 14 Deployment & Monitoring).
void configureGlobalErrorHandlers([TelemetryService? telemetry]) {
  final service = telemetry ?? TelemetryService.instance;
  service.setAppMetadata(
    version: '1.5.0',
    buildNumber: 15,
    releaseTrack: 'hardened_release',
  );

  FlutterError.onError = (FlutterErrorDetails details) {
    service.recordFlutterFatalError(details);
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    service.recordError(error, stack, fatal: true);
    return true;
  };
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Pasang global error handlers setelah inisialisasi binding/telemetry
  configureGlobalErrorHandlers();

  // Register background handler (top-level) sebelum inisialisasi runApp
  registerBackgroundHandler();

  try {
    await requestNotificationPermission();
  } catch (e, stack) {
    TelemetryService.instance.recordError(
      e,
      stack,
      fatal: false,
      reason: 'Notification permission skipped or unconfigured',
    );
    SecureLogger.logError('Notification permission skipped or unconfigured', e);
  }

  runApp(const ProviderScope(child: CampusNotifyApp()));
}

class RouterNotifier extends ChangeNotifier {
  final Ref ref;

  RouterNotifier(this.ref) {
    ref.listen<AsyncValue<bool>>(
      authStateProvider,
      (previous, next) => notifyListeners(),
    );
  }
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  final router = GoRouter(
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final loggedIn = authState.value ?? false;
      final goingLogin = state.matchedLocation == AppRoutes.login;

      if (!loggedIn && !goingLogin) return AppRoutes.login;
      if (loggedIn && goingLogin) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.announcementPattern,
        builder: (context, state) =>
            AnnouncementPage(id: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.chat,
        builder: (context, state) => const ChatScreen(),
      ),
      GoRoute(
        path: AppRoutes.telemetry,
        builder: (context, state) => const TelemetryMonitorPage(),
      ),
    ],
  );

  return router;
});

class CampusNotifyApp extends ConsumerStatefulWidget {
  const CampusNotifyApp({super.key});

  @override
  ConsumerState<CampusNotifyApp> createState() => _CampusNotifyAppState();
}

class _CampusNotifyAppState extends ConsumerState<CampusNotifyApp> {
  @override
  void initState() {
    super.initState();
    _setupPushNotifications();
  }

  Future<void> _setupPushNotifications() async {
    final router = ref.read(routerProvider);

    // 1. Inisialisasi local notification plugin
    await initLocalNotifications(
      onSelectNotification: (route) {
        router.go(route);
      },
    );

    // 2. Pasang listener foreground & background
    listenNotificationHandlers((route) {
      router.go(route);
    });

    // 3. Tangani notifikasi saat aplikasi dibuka dari terminated state
    await handleTerminatedNotification((route) {
      router.go(route);
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Campus Notify',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E88E5),
          brightness: Brightness.light,
        ),
      ),
      routerConfig: router,
    );
  }
}
