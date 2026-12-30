import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/i18n.dart';
import '../features/auth/auth_controller.dart';
import '../native/kit/glass_header.dart';
import '../native/kit/theme.dart';
import 'partner_config.dart';
import 'partner_home.dart';
import 'partner_sign_in.dart';
import 'partner_version.dart';

/// Where the Partner app is: sign-in, or the home of the signed-in role.
/// Inner screens open with Navigator.push from there.
final partnerRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authStateProvider);
  final router = GoRouter(
    initialLocation: '/',
    // The glass top bar (iOS 26) follows the page on screen, as in the customer app.
    observers: [glassHeaderObserver],
    refreshListenable: auth,
    redirect: (context, state) {
      final atSignIn = state.matchedLocation == '/sign-in';
      if (!auth.signedIn) return atSignIn ? null : '/sign-in';
      return atSignIn ? '/' : null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, __) => const PartnerHome()),
      GoRoute(path: '/sign-in', builder: (_, __) => const PartnerSignIn()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// SarvaMed Partner: one app for pharmacies and delivery partners.
class PartnerApp extends ConsumerWidget {
  const PartnerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(partnerRouterProvider);
    final title = ref.watch(partnerAppKindProvider).title;
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, lang, __) => MaterialApp.router(
        key: ValueKey(lang),
        title: title,
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        locale: Locale(lang, 'IN'),
        supportedLocales: const [Locale('en', 'IN'), Locale('hi', 'IN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          // Too old a build: only the update; an older one: a banner.
          child = PartnerVersionGate(child: child!);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 1, maxScaleFactor: 1.3)),
            // iOS 26: the pages' top buttons live in one native glass strip
            // above every page, as in the customer app (lib/app.dart).
            child: glassHeaderOn
                ? Directionality(
                    textDirection: TextDirection.ltr,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (n) {
                        GlassHeader.instance.onScroll(n);
                        return false;
                      },
                      child: Stack(children: [Positioned.fill(child: child), const GlassHeaderHost()]),
                    ),
                  )
                : child,
          );
        },
      ),
    );
  }
}
