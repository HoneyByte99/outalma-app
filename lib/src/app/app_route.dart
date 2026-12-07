import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A route whose screen is a material_ui [MaterialPage].
///
/// go_router picks its page type by looking for the framework MaterialApp,
/// which the material_ui app is not: left to itself it builds a page with no
/// transition, so no slide and no swipe back on iOS. Every app route goes
/// through here instead of a bare GoRoute.
GoRoute appRoute({
  required String path,
  String? name,
  required Widget Function(BuildContext context, GoRouterState state) builder,
  GoRouterRedirect? redirect,
  List<RouteBase> routes = const <RouteBase>[],
}) {
  return GoRoute(
    path: path,
    name: name,
    redirect: redirect,
    routes: routes,
    pageBuilder: (context, state) => MaterialPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: <String, String>{
        ...state.pathParameters,
        ...state.uri.queryParameters,
      },
      restorationId: state.pageKey.value,
      child: builder(context, state),
    ),
  );
}
