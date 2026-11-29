import 'package:flutter/material.dart';

/// For links to screens that are built in a later step.
void showComingSoon(BuildContext context, String what) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$what is coming in the next update.')));
}
