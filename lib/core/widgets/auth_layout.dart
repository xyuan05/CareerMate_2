import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../theme/app_theme.dart';
import 'app_photo.dart';
import 'brand_mark.dart';

/// Shared layout for the account-access screens (login, register, password reset):
/// a dark branded header with a white sheet holding the form.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.footer,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final Widget? footer;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.inkGradient),
        child: Stack(
          children: [
            // Photo behind the header; the white sheet slides over its lower edge.
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 460,
              child: ShadedPhoto(
                AppImages.login,
                alignment: Alignment(0, -0.4),
                fromBottom: true,
                strength: 0.95,
              ),
            ),
            SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Header(showBack: showBack),
                          Expanded(
                            child: Container(
                              decoration: const BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(32),
                                ),
                              ),
                              padding: EdgeInsets.fromLTRB(
                                24,
                                32,
                                24,
                                24 + bottomInset,
                              ),
                              // Yellow link text is hard to read on white, so links here are dark.
                              child: TextButtonTheme(
                                data: TextButtonThemeData(
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.text,
                                    textStyle: textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 440,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          title,
                                          style: textTheme.headlineSmall
                                              ?.copyWith(letterSpacing: -0.5),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          subtitle,
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: AppColors.textSecondary,
                                            height: 1.4,
                                          ),
                                        ),
                                        const SizedBox(height: 24),
                                        ...children,
                                        if (footer != null) ...[
                                          const Spacer(),
                                          const SizedBox(height: 16),
                                          footer!,
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.showBack});

  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 40,
                child: showBack
                    ? IconButton(
                        tooltip: 'Back',
                        padding: EdgeInsets.zero,
                        alignment: Alignment.centerLeft,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const BrandMark(size: 48),
                  const SizedBox(width: 14),
                  Text(
                    AppConstants.appName,
                    style: textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'AI career preparation for fresh graduates',
                style: textTheme.titleLarge?.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
