import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import './custom_icon_widget.dart';

// V4 — Gradient AppBar

class AppBarWidget extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final List<Widget>? actions;
  final bool useGradient;
  final VoidCallback? onBack;

  const AppBarWidget({
    super.key,
    required this.title,
    this.showBack = false,
    this.actions,
    this.useGradient = true,
    this.onBack,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: useGradient
          ? const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.primary, Color(0xFF9F67F5)],
              ),
            )
          : null,
      child: AppBar(
        backgroundColor: useGradient
            ? Colors.transparent
            : AppTheme.surfaceLight,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: showBack
            ? IconButton(
                onPressed: onBack ?? () => Navigator.of(context).pop(),
                icon: CustomIconWidget(
                  iconName: 'arrow_back_ios_new',
                  color: useGradient ? Colors.white : AppTheme.primary,
                  size: 20,
                ),
              )
            : null,
        title: Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: useGradient ? Colors.white : const Color(0xFF1C1917),
          ),
        ),
        centerTitle: !showBack,
        actions: actions,
      ),
    );
  }
}
