import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class SarvaMedApp extends ConsumerWidget {
  const SarvaMedApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SarvaMed',
      debugShowCheckedModeBanner: false,
      theme: SmTheme.light(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
