import 'package:flutter/foundation.dart';

/// Small bits of flow state shared between screens.

/// The payment method picked in the cart ("Google Pay", "PhonePe", ...).
String payMethod = 'Google Pay';

/// The app language picked on the Language screen.
String appLanguage = 'English';

/// Whether the wallet pays first at checkout.
bool useWallet = true;

/// The order just placed (its public id), for tracking and delivery.
String? lastOrderId;

/// Which family member the report analysis is about.
int analysisMemberId = 2;

/// Bumped whenever something changes server data, so lists refetch.
final ValueNotifier<int> dataVersion = ValueNotifier<int>(0);

/// How the app speaks of a family member: "Papa", "Maa" or a first name.
String memberName(Map<String, dynamic> m) => switch (m['relation']) {
      'father' => 'Papa',
      'mother' => 'Maa',
      _ => '${m['name']}'.split(' ').first,
    };
