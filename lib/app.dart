import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'native/kit/theme.dart';

class SarvaMedApp extends ConsumerWidget {
  const SarvaMedApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SarvaMed',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
