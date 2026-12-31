import 'package:flutter/widgets.dart';

/// Lets screens refresh when the player returns to them, however many
/// screens were closed or replaced in between.
final RouteObserver<PageRoute<dynamic>> appRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
