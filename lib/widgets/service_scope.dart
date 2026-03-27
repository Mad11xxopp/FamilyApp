import 'package:flutter/material.dart';
import '../services/service_locator.dart';

/// InheritedWidget that makes the [ServiceLocator] available to every widget
/// in the tree via `ServiceScope.of(context)`.
class ServiceScope extends InheritedWidget {
  final ServiceLocator locator;

  const ServiceScope({
    super.key,
    required this.locator,
    required super.child,
  });

  static ServiceLocator of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ServiceScope>()!.locator;

  @override
  bool updateShouldNotify(ServiceScope oldWidget) =>
      locator != oldWidget.locator;
}
