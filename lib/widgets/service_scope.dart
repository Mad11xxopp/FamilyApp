import 'package:flutter/widgets.dart';

import '../services/service_locator.dart';

/// Stable app-level holder for [ServiceLocator].
/// It is intentionally not a widget or inherited scope.
class ServiceScope {
  static ServiceLocator? _current;

  static void setLocator(ServiceLocator locator) => _current = locator;

  static ServiceLocator of(BuildContext context) => read(context);

  static ServiceLocator read(BuildContext context) {
    final locator = _current;
    assert(locator != null, 'ServiceScope locator is not initialized.');
    return locator!;
  }
}
