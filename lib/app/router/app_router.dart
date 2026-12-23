import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/features.dart';
import '../../features/catalogue/presentation/vin/pages/vin_search_page.dart';
import '../../features/account/presentation/pages/account_page.dart';
import '../../features/account/presentation/pages/addresses_page.dart';
import '../../features/account/presentation/pages/change_password_page.dart';
import '../../features/account/presentation/pages/delete_account_page.dart';
import '../../features/account/presentation/pages/garage_page.dart';
import '../../features/account/presentation/pages/personal_info_page.dart';
import '../../features/account/presentation/pages/pro_account_page.dart';
import '../../features/account/presentation/pages/profile_page.dart';
import '../../features/account/presentation/pages/settings_page.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/guest.dart';
import '../../features/auth/presentation/pages/phone_auth_page.dart';
import '../../features/cart/presentation/pages/cart_page.dart';
import '../../features/cart/presentation/pages/checkout_page.dart';
import '../../features/cart/domain/entities/checkout.dart';
import '../../features/catalogue/domain/entities/product.dart';
import '../../features/catalogue/presentation/browse/pages/brand_models_page.dart';
import '../../features/catalogue/presentation/browse/pages/catalogue_page.dart';
import '../../features/catalogue/presentation/browse/pages/model_catalogue_page.dart';
import '../../features/catalogue/presentation/home/pages/home_page.dart';
import '../../features/catalogue/presentation/product/pages/product_page.dart';
import '../../features/catalogue/presentation/search/pages/search_page.dart';
import '../../features/onboarding/domain/onboarding_store.dart';
import '../../features/onboarding/presentation/pages/onboarding_page.dart';
import '../../features/messaging/presentation/pages/messages_page.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../../features/orders/presentation/pages/order_detail_page.dart';
import '../../features/orders/presentation/pages/orders_page.dart';
import '../../features/statuses/presentation/pages/status_viewer_page.dart';
import '../../features/videos/presentation/pages/video_feed_page.dart';
import '../shell/app_shell.dart';
import '../shell/splash_page.dart';
import '../../features/watch/presentation/favorites_page.dart';
import 'routes.dart';
import 'stream_listenable.dart';

/// Navigation de l'application.
///
/// - Onglets (StatefulShellRoute) : chaque onglet garde sa pile et son défilement.
/// - Fiche produit, commandes : plein écran au-dessus des onglets.
/// - Boutique ouverte sans compte ([Routes.guestAllowed]) : catalogue, pièces, vidéos, statuts, panier.
///   Le reste exige une session ; après connexion, retour à la page demandée (`?from=`).
/// - Premier lancement sans session : présentation ([OnboardingPage]) avant la boutique.
GoRouter createRouter(AuthBloc auth, {required OnboardingStore onboarding, String initialLocation = Routes.home}) {
  final rootKey = GlobalKey<NavigatorState>();
  // Vidéos et statuts masqués : un lien partagé avant ouvre l'accueil.
  String? videosClosed(BuildContext _, GoRouterState _) => Features.videos ? null : Routes.home;
  String? statusesClosed(BuildContext _, GoRouterState _) => Features.statuses ? null : Routes.home;
  const publicPaths = {Routes.login, Routes.register, Routes.onboarding};

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    // Seulement à la fin du démarrage. Un rafraîchissement recrée les pages empilées et leur `push` ne
    // rend plus jamais la main : à la connexion c'est donc [PhoneAuthPage] qui navigue, à la
    // déconnexion c'est l'application (retour à l'accueil).
    refreshListenable: StreamListenable(auth.stream.map((s) => s.status == AuthStatus.unknown).distinct()),
    redirect: (context, state) {
      final status = auth.state.status;
      final path = state.matchedLocation;
      if (status == AuthStatus.unknown) {
        return path == '/splash' ? null : '/splash?from=${Uri.encodeComponent(state.uri.toString())}';
      }

      final isPublic = publicPaths.contains(path);
      if (status == AuthStatus.unauthenticated) {
        if (path == Routes.onboarding) return null;
        final from = isPublic || path == '/splash' ? state.uri.queryParameters['from'] : state.uri.toString();
        String withFrom(String target) =>
            from == null || from == Routes.home ? target : '$target?from=${Uri.encodeComponent(from)}';
        if (!onboarding.seen) return withFrom(Routes.onboarding);
        if (isPublic) return null;
        if (!Routes.guestAllowed(from ?? Routes.home)) return withFrom(Routes.login);
        if (path == '/splash') return from ?? Routes.home;
      } else if (!onboarding.seen) {
        // Connecté (session déjà présente après une mise à jour) : pas de présentation ensuite.
        onboarding.markSeen();
      }
      // Connecté : on quitte la connexion / l'écran de démarrage.
      if (isPublic || path == '/splash') {
        final from = state.uri.queryParameters['from'];
        return (from != null && from.startsWith('/boutique')) ? from : Routes.home;
      }
      // Lien du site « /boutique?categorie=… » : ouvert sur l'écran de recherche.
      final q = state.uri.queryParameters;
      if (path == Routes.home && q.keys.any(const {'q', 'categorie', 'marque', 'modele', 'annee'}.contains)) {
        return Uri(path: Routes.search, queryParameters: q).toString();
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashPage()),
      GoRoute(
        path: Routes.onboarding,
        builder: (_, state) => OnboardingPage(from: state.uri.queryParameters['from']),
      ),
      // Connexion et inscription : même écran (numéro + code). `/inscription` reste pour les liens du site.
      GoRoute(path: Routes.login, builder: (_, _) => const PhoneAuthPage()),
      GoRoute(path: Routes.register, builder: (_, _) => const PhoneAuthPage()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const SessionScope(child: HomePage()),
              ),
            ],
          ),
          // Onglet Catalogue : Marque → Modèle → Pièces ; la recherche libre partage l'onglet.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.catalogue,
                builder: (_, _) => const SessionScope(child: CataloguePage()),
                routes: [
                  GoRoute(
                    path: ':brandId',
                    builder: (_, state) => BrandModelsPage(brandId: state.pathParameters['brandId']!),
                    routes: [
                      GoRoute(
                        path: ':modelId',
                        builder: (_, state) => SessionScope(
                          child: ModelCataloguePage(
                            brandId: state.pathParameters['brandId']!,
                            modelId: state.pathParameters['modelId']!,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.cart,
                builder: (_, _) => const SessionScope(child: CartPage()),
                routes: [
                  GoRoute(path: 'validation', parentNavigatorKey: rootKey, builder: (_, _) => const CheckoutPage()),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.messages,
                builder: (_, _) => const SignedInOnly(
                  icon: Icons.forum_outlined,
                  title: 'Une question sur une pièce ?',
                  text: 'Connectez-vous pour écrire à l\'équipe Kickas et envoyer la photo de votre pièce.',
                  child: MessagesPage(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.account,
                builder: (_, _) => const SignedInOnly(
                  icon: Icons.person_outline_rounded,
                  title: 'Votre compte Kickas',
                  text: 'Suivez vos commandes et enregistrez votre véhicule pour voir les pièces qui lui vont.',
                  showSettings: true,
                  child: AccountPage(),
                ),
                routes: [
                  GoRoute(path: 'pro', parentNavigatorKey: rootKey, builder: (_, _) => const ProAccountPage()),
                  GoRoute(
                    path: 'informations',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const PersonalInfoPage(),
                  ),
                  GoRoute(path: 'garage', parentNavigatorKey: rootKey, builder: (_, _) => const GaragePage()),
                  GoRoute(path: 'adresses', parentNavigatorKey: rootKey, builder: (_, _) => const AddressesPage()),
                  GoRoute(path: 'securite', parentNavigatorKey: rootKey, builder: (_, _) => const ChangePasswordPage()),
                  GoRoute(path: 'supprimer', parentNavigatorKey: rootKey, builder: (_, _) => const DeleteAccountPage()),
                  GoRoute(path: 'profil', parentNavigatorKey: rootKey, builder: (_, _) => const ProfilePage()),
                  GoRoute(path: 'parametres', parentNavigatorKey: rootKey, builder: (_, _) => const SettingsPage()),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/boutique/produits/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) => SessionScope(
          child: ProductPage(
            productId: state.pathParameters['id']!,
            preview: state.extra is Product ? state.extra! as Product : null,
          ),
        ),
        routes: [
          // Lien profond possible : sans `extra`, le récapitulatif se limite à la quantité.
          GoRoute(
            path: 'acheter',
            parentNavigatorKey: rootKey,
            builder: (_, state) => CheckoutPage(
              buyNow: state.extra is BuyNowItem
                  ? state.extra! as BuyNowItem
                  : BuyNowItem(
                      productId: state.pathParameters['id']!,
                      quantity: int.tryParse(state.uri.queryParameters['qte'] ?? '') ?? 1,
                    ),
            ),
          ),
        ],
      ),
      // Recherche plein écran, ouverte par-dessus l'onglet courant (accueil, catalogue, panier…) :
      // le retour ramène là où l'on était, sans basculer sur l'onglet Catalogue.
      GoRoute(
        path: Routes.search,
        parentNavigatorKey: rootKey,
        builder: (_, state) => SearchPage(initial: Routes.queryFrom(state.uri.queryParameters)),
      ),
      GoRoute(
        path: Routes.vin,
        parentNavigatorKey: rootKey,
        builder: (_, state) => VinSearchPage(returnMatch: state.uri.queryParameters['retour'] == '1'),
      ),
      GoRoute(
        path: '/boutique/statuts/:id',
        redirect: statusesClosed,
        parentNavigatorKey: rootKey,
        pageBuilder: (_, state) => CustomTransitionPage(
          key: state.pageKey,
          fullscreenDialog: true,
          transitionDuration: const Duration(milliseconds: 200),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
          child: StatusViewerPage(statusId: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: Routes.videos,
        parentNavigatorKey: rootKey,
        redirect: videosClosed,
        builder: (_, _) => const VideoFeedPage(),
      ),
      GoRoute(
        path: '${Routes.videos}/:id',
        parentNavigatorKey: rootKey,
        redirect: videosClosed,
        builder: (_, state) => VideoFeedPage(firstId: state.pathParameters['id']),
      ),
      GoRoute(path: Routes.notifications, parentNavigatorKey: rootKey, builder: (_, _) => const NotificationsPage()),
      GoRoute(path: Routes.favorites, parentNavigatorKey: rootKey, builder: (_, _) => const FavoritesPage()),
      GoRoute(
        path: Routes.orders,
        parentNavigatorKey: rootKey,
        builder: (_, _) => const OrdersPage(),
        routes: [
          GoRoute(
            path: ':id',
            parentNavigatorKey: rootKey,
            builder: (_, state) => OrderDetailPage(
              orderId: state.pathParameters['id']!,
              payNow: state.uri.queryParameters['payer'] == '1',
            ),
          ),
        ],
      ),
    ],
  );
}
