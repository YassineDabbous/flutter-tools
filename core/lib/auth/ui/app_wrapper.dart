import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Applies app lifecycle and routing hooks for the shared session state.
class AppWrapper extends StatefulWidget {
  final Widget child;
  const AppWrapper({super.key, required this.child});

  @override
  State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper> {
  AuthResponse? _activatedSession;

  @override
  void initState() {
    super.initState();
    final restored = auth().currentUser;
    if (restored == null) return;
    // Apply the restored session after the widget tree's first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(restored, auth().currentUser)) {
        _activateSession(restored);
      }
    });
  }

  void _whenNavigatorReady(VoidCallback action) {
    if (!mounted) return;
    if (Core.ctx != null) {
      action();
      return;
    }
    // GoRouter may still be resolving the initial route after the first frame.
    // Check again when Flutter renders its next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _whenNavigatorReady(action);
    });
  }

  void _activateSession(AuthResponse session) {
    if (identical(_activatedSession, session)) return;
    _activatedSession = session;
    final initializer = Core.get<I>();
    if (!initializer.handlesAuthEvents) initializer.activate(user: session);
    _whenNavigatorReady(() => _redirectAfterLogin(session));
  }

  Future<void> _redirectAfterLogin(AuthResponse session) async {
    if (!identical(session, auth().currentUser)) return;
    final routes = Core.get<R>();
    final location = Core.nav.path;
    final path = Uri.tryParse(location)?.path ?? location;
    if (!routes.isGuestPath(path) && path != routes.accounts()) return;
    // The app can perform checks before choosing a destination. If the session
    // or screen changes while we wait, leave the current navigation alone.
    final destination = await routes.redirectAfterLogin;
    if (mounted &&
        identical(session, auth().currentUser) &&
        Core.ctx != null &&
        Core.nav.path == location &&
        destination != location) {
      // Navigation history follows the app's navigator implementation.
      Core.nav.navigate(destination);
    }
  }

  void _listener(BuildContext context, AuthenticationState state) {
    if (state is AuthenticationAuthenticated) {
      if (identical(state.auth, auth().currentUser)) {
        _activateSession(state.auth);
      }
      return;
    }
    if (state is! AuthenticationLogout && state is! AuthenticationLogoutHard) {
      return;
    }

    // Stop session-bound services even when a guest screen is already open.
    _activatedSession = null;
    final initializer = Core.get<I>();
    if (!initializer.handlesAuthEvents) initializer.deactivate();
    final cubit = context.read<AuthenticationCubit>();
    _whenNavigatorReady(() => _redirectAfterLogout(cubit, state));
  }

  Future<void> _redirectAfterLogout(
    AuthenticationCubit cubit,
    AuthenticationState state,
  ) async {
    if (!identical(cubit.state, state)) return;
    final routes = Core.get<R>();
    final location = Core.nav.path;
    if (routes.isGuestPath(Uri.tryParse(location)?.path ?? location)) return;
    final destination = await (state is AuthenticationLogoutHard
        ? routes.redirectAfterHardLogout
        : routes.redirectAfterLogout);
    // A new sign-in may complete while the logout destination is resolving.
    if (mounted &&
        identical(cubit.state, state) &&
        auth().guest() &&
        Core.ctx != null) {
      Core.nav.navigate(destination);
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<AuthenticationCubit, AuthenticationState>(
        listener: _listener,
        child: widget.child,
      );
}
