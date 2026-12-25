import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/device/app_lock.dart';
import 'core/device/device_sync.dart';
import 'core/i18n.dart';
import 'core/router/app_router.dart';
import 'native/kit/glass_header.dart';
import 'native/kit/keyboard_done.dart';
import 'native/kit/theme.dart';
import 'native/push_links.dart';
import 'native/screens/config_gate.dart';

class SarvaMedApp extends ConsumerWidget {
  const SarvaMedApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, lang, __) => MaterialApp.router(
        key: ValueKey(lang),
        title: 'SarvaMed',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        locale: Locale(lang, 'IN'),
        supportedLocales: const [Locale('en', 'IN'), Locale('hi', 'IN')],
        // iOS controls (date wheels, copy and paste) in the app's language.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        // Follow the phone's text size, up to 160%. The main screens are
        // tested at 160% (test/native/large_text_test.dart); compact visuals
        // cap their own text with TextCap.
        builder: (context, child) => KeyboardDone(
            child: Builder(builder: (context) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: mq.textScaler.clamp(minScaleFactor: 1, maxScaleFactor: 1.6)),
            child: DeviceSync(
              router: router,
              child: PushLinks(
                router: router,
                child: ConfigGate(
                child: AppLockGate(
                  // iOS 26: the pages' top buttons live in one native glass
                  // strip above every page, so they morph from page to page.
                  child: glassHeaderOn
                      ? Directionality(
                          textDirection: TextDirection.ltr,
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (n) {
                              GlassHeader.instance.onScroll(n);
                              return false;
                            },
                            child: Stack(children: [Positioned.fill(child: child!), const GlassHeaderHost()]),
                          ),
                        )
                      : child!,
                  ),
                ),
              ),
            ),
          );
        })),
      ),
    );
  }
}
