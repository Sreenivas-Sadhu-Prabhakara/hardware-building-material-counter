import 'package:flutter/material.dart';

import '../data/app_state.dart';

/// Makes the one [AppState] available to the whole widget tree and rebuilds
/// listeners when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({required AppState state, required super.child, super.key})
      : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope found in context');
    return scope!.notifier!;
  }
}
