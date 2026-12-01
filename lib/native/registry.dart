import 'package:flutter/widgets.dart';

import 'screens/home.dart';
import 'screens/account.dart';
import 'screens/family_hub.dart';
import 'screens/med_detail.dart';
import 'screens/orders.dart';
import 'screens/records.dart';
import 'screens/rx_camera.dart';
import 'screens/rx_cart.dart';
import 'screens/rx_review.dart';
import 'screens/rx_upload.dart';
import 'screens/rx_verify.dart';
import 'screens/search.dart';

/// Screens rebuilt natively, by design name. Everything else still renders
/// from the design until its native version lands here.
final Map<String, WidgetBuilder> nativeScreens = {
  'Home': (_) => const HomeScreen(),
  'Orders': (_) => const OrdersScreen(),
  'FamilyHub': (_) => const FamilyHubScreen(),
  'Records': (_) => const RecordsScreen(),
  'Account': (_) => const AccountScreen(),
  'Search': (_) => const SearchScreen(),
  'MedDetail': (_) => const MedDetailScreen(),
  'RxCart': (_) => const RxCartScreen(),
  'RxUpload': (_) => const RxUploadScreen(),
  'RxCamera': (_) => const RxCameraScreen(),
  'RxReview': (_) => const RxReviewScreen(),
  'RxVerify': (_) => const RxVerifyScreen(),
};

/// Tab roots (shown inside the shell, never pushed).
const Map<String, String> nativeTabs = {
  'Home': '/home',
  'Orders': '/orders',
  'FamilyHub': '/family',
  'Records': '/records',
  'Account': '/account',
};
