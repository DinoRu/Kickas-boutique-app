import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:go_router/go_router.dart';

import '../core/config/features.dart';
import '../core/di/injection.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/cart/presentation/bloc/cart_bloc.dart';
import '../features/location/presentation/bloc/location_cubit.dart';
import '../features/messaging/presentation/bloc/unread_cubit.dart';
import '../features/notifications/domain/entities/app_notification.dart';
import '../features/notifications/presentation/bloc/notification_badge_cubit.dart';
import '../features/statuses/presentation/bloc/statuses_cubit.dart';
import '../features/watch/presentation/watch_cubit.dart';
import '../core/media/video_autoplay.dart';
import '../core/push/push_registrar.dart';
import 'live_updates.dart';
import 'router/routes.dart';
import 'theme/app_colors.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';

/// Racine : BLoC globaux (session, panier, non-lus) + routeur.
class KickasApp extends StatefulWidget {
  const KickasApp({super.key});

  @override
  State<KickasApp> createState() => _KickasAppState();
}

class _KickasAppState extends State<KickasApp> with WidgetsBindingObserver {
  late final AuthBloc _auth = AuthBloc(sl(), sessionEvents: sl())..add(const AuthStarted());
  late final CartBloc _cart = CartBloc(sl());
  late final UnreadCubit _unread = UnreadCubit(sl());
  late final NotificationBadgeCubit _notifications = NotificationBadgeCubit(sl());
  late final LocationCubit _location = LocationCubit(sl(), sl(), sl());
  late final StatusesCubit _statuses = StatusesCubit(sl());
  late final WatchCubit _watch = WatchCubit(sl());
  late final GoRouter _router = createRouter(_auth, onboarding: sl());
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final ThemeData _light = AppTheme.light();
  final ThemeData _dark = AppTheme.dark();
  late final LiveUpdates _live = LiveUpdates(
    unread: _unread,
    notifications: _notifications,
    repository: sl(),
    onNotification: _showBanner,
    isReadingMessages: () => _currentPath.startsWith(Routes.messages),
  );

  bool _wasSignedIn = false;

  /// Session expirée, compte supprimé, serveur injoignable au démarrage.
  void _showSessionMessage(String message) => _messenger.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        persist: false,
        action: SnackBarAction(label: 'Se connecter', onPressed: () => _router.push(Routes.login)),
      ),
    );

  String get _currentPath => _router.routerDelegate.currentConfiguration.uri.path;

  /// Bandeau en haut de l'écran : titre et extrait de la notification, « Voir » ouvre la page liée.
  void _showBanner(AppNotification n) {
    final route = n.route ?? (n.kind == NotificationKind.message ? Routes.messages : Routes.notifications);
    // Déjà dans la discussion : le message s'y affiche, pas besoin de bandeau.
    if (n.kind == NotificationKind.message && _currentPath.startsWith(Routes.messages)) return;
    final messenger = _messenger.currentState;
    if (messenger == null) return;
    messenger
      ..hideCurrentMaterialBanner()
      ..showMaterialBanner(
        MaterialBanner(
          backgroundColor: AppColors.brand,
          dividerColor: Colors.transparent,
          elevation: 3,
          leading: Icon(
            n.kind == NotificationKind.message ? Icons.forum_rounded : Icons.notifications_active_outlined,
            color: Colors.white,
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                n.title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
              ),
              if (n.body.isNotEmpty)
                Text(
                  n.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.borderStrong, fontSize: 13),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: messenger.hideCurrentMaterialBanner,
              child: Text('Plus tard', style: TextStyle(color: AppColors.borderStrong)),
            ),
            TextButton(
              onPressed: () {
                messenger.hideCurrentMaterialBanner();
                _open(route);
              },
              child: const Text(
                'Voir',
                style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
    // Le bandeau se retire seul s'il n'est pas touché.
    Future.delayed(const Duration(seconds: 8), () => _messenger.currentState?.hideCurrentMaterialBanner());
  }

  void _open(String route) => Routes.isTab(route) ? _router.go(route) : _router.push(route);

  @override
  void initState() {
    super.initState();
    sl<PushRegistrar>()
      ..onOpen = _open
      ..onReceived = _live.tick;
    WidgetsBinding.instance.addObserver(this);
  }

  /// Retour au premier plan : panier et non-lus peuvent avoir changé (site, notification).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _auth.state.status == AuthStatus.unauthenticated) {
      // Session enregistrée mais serveur injoignable au démarrage : on la reprend. Sans effet pour un visiteur.
      _auth.add(const AuthStarted());
    }
    if (state == AppLifecycleState.resumed && _auth.state.status == AuthStatus.authenticated) {
      _cart.add(const CartLoaded());
      if (Features.statuses) _statuses.load();
      _watch.load(); // une alerte « Prévenez-moi » a pu partir entre-temps
      _live.start();
    } else if (state == AppLifecycleState.paused) {
      _live.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live.stop();
    sl<PushRegistrar>().dispose();
    _router.dispose();
    _auth.close();
    _cart.close();
    _unread.close();
    _notifications.close();
    _location.close();
    _statuses.close();
    _watch.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: _auth),
        BlocProvider.value(value: _cart),
        BlocProvider.value(value: _unread),
        BlocProvider.value(value: _notifications),
        BlocProvider.value(value: _location),
        BlocProvider.value(value: _statuses),
        BlocProvider.value(value: _watch),
        BlocProvider.value(value: sl<ThemeController>()),
        BlocProvider.value(value: sl<VideoAutoplayController>()),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        listenWhen: (a, b) => a.status != b.status,
        listener: (context, state) {
          if (state.status == AuthStatus.authenticated) {
            _cart.add(const CartLoaded());
            _live.start();
            _watch.load();
            sl<PushRegistrar>().signedIn();
            _location.load();
            if (Features.statuses) _statuses.load();
          } else if (state.status == AuthStatus.unauthenticated) {
            _live.stop();
            _messenger.currentState?.hideCurrentMaterialBanner();
            _cart.add(const CartReset());
            _unread.reset();
            _notifications.reset();
            _location.reset();
            _statuses.reset();
            _watch.reset();
            // La boutique reste ouverte au visiteur, avec le panier gardé sur le téléphone.
            _cart.add(const CartLoaded());
            _location.load(guest: true);
            if (Features.statuses) _statuses.load();
            if (_wasSignedIn) _router.go(Routes.home);
            if (state.message != null) _showSessionMessage(state.message!);
          }
          _wasSignedIn = state.status == AuthStatus.authenticated;
        },
        child: BlocBuilder<ThemeController, ThemeMode>(
          builder: (context, mode) => MaterialApp.router(
            title: 'Kickas',
            debugShowCheckedModeBanner: false,
            theme: _light,
            darkTheme: _dark,
            themeMode: mode,
            builder: (context, child) => PaletteScope(child: child ?? const SizedBox.shrink()),
            routerConfig: _router,
            scaffoldMessengerKey: _messenger,
            locale: const Locale('fr', 'FR'),
            supportedLocales: const [Locale('fr', 'FR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
          ),
        ),
      ),
    );
  }
}
