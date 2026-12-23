import 'package:flutter/material.dart';

import '../../native/kit/kit.dart';

/// The delivery partner's home. A placeholder until the rider screens land
/// (they replace this file and keep the class name).
class RiderHome extends StatelessWidget {
  const RiderHome({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: kBg,
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: T('Rider screens are coming soon.', size: 17, w: 700, align: TextAlign.center),
          ),
        ),
      );
}
