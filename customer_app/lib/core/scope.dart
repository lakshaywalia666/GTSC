import 'package:flutter/material.dart';

import 'store.dart';

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
    : super(notifier: store);
  static Store of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

void requireSignIn(
  BuildContext context, {
  int section = 0,
  bool bag = false,
  String? report,
}) {
  final store = StoreScope.of(context);
  Navigator.of(context).popUntil((route) => route.isFirst);
  store.startSignIn(section: section, bag: bag, report: report);
}
