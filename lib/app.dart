import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'models/history_record.dart';
import 'providers/app_state.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/compatibility/compatibility_screen.dart';
import 'screens/history/history_detail_screen.dart';
import 'screens/history/history_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/interview/interview_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/recommend/recommend_screen.dart';
import 'screens/recommend/role_details_screen.dart';
import 'screens/resume/resume_screen.dart';
import 'screens/shell/main_shell.dart';
import 'screens/shell/splash_screen.dart';
import 'screens/shell/tools_hub_screen.dart';

/// Pure redirect rule, kept separate so it can be unit tested.
String? authRedirect({
  required bool authResolved,
  required bool loggedIn,
  required String location,
  bool passwordRecovery = false,
}) {
  if (!authResolved) return location == '/splash' ? null : '/splash';
  // A password-reset link signs the user in only to set a new password (FR03).
  if (passwordRecovery && loggedIn) {
    return location == '/reset-password' ? null : '/reset-password';
  }
  if (location == '/reset-password') return loggedIn ? '/home' : '/login';
  if (location == '/splash') return loggedIn ? '/home' : '/login';

  const publicRoutes = {'/login', '/register', '/forgot-password'};
  final onPublic = publicRoutes.contains(location);
  if (!loggedIn && !onPublic) return '/login';
  if (loggedIn && onPublic) return '/home';
  return null;
}

class CareerMateApp extends StatefulWidget {
  const CareerMateApp({super.key});

  @override
  State<CareerMateApp> createState() => _CareerMateAppState();
}

class _CareerMateAppState extends State<CareerMateApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    _router = GoRouter(
      initialLocation: '/splash',
      refreshListenable: appState.authChanges,
      redirect: (context, state) => authRedirect(
        authResolved: appState.authResolved,
        loggedIn: appState.isLoggedIn,
        location: state.matchedLocation,
        passwordRecovery: appState.passwordRecovery,
      ),
      routes: [
        GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
        GoRoute(
          path: '/forgot-password',
          builder: (_, _) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: '/reset-password',
          builder: (_, _) => const ResetPasswordScreen(),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              MainShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/resume',
                  builder: (_, _) => const ResumeScreen(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tools',
                  builder: (_, _) => const ToolsHubScreen(),
                  routes: [
                    GoRoute(
                      path: 'compatibility',
                      builder: (_, _) => const CompatibilityScreen(),
                    ),
                    GoRoute(
                      path: 'recommend',
                      builder: (_, _) => const RecommendScreen(),
                      routes: [
                        GoRoute(
                          path: 'details',
                          builder: (_, state) {
                            final extra = state.extra;
                            if (extra is! RoleDetailsArgs) {
                              return const RecommendScreen();
                            }
                            return RoleDetailsScreen(args: extra);
                          },
                        ),
                      ],
                    ),
                    GoRoute(
                      path: 'interview',
                      builder: (_, state) => InterviewScreen(
                        initialRole: state.uri.queryParameters['role'],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/history',
                  builder: (_, _) => const HistoryScreen(),
                  routes: [
                    GoRoute(
                      path: ':type/:id',
                      builder: (context, state) {
                        final type = HistoryType.fromKey(
                          state.pathParameters['type'],
                        );
                        return HistoryDetailScreen(
                          type: type ?? HistoryType.resumeAnalysis,
                          id: state.pathParameters['id']!,
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/profile',
                  builder: (_, _) => const ProfileScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,
    );
  }
}
