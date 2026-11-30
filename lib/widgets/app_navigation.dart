import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import './custom_icon_widget.dart';

// V2 — Floating Pill BottomNav
// Detached bar floating above content with AnimatedContainer active indicator

class _TabSpec {
  final String label;
  final String icon;
  final String selectedIcon;
  final int? branchIndex; // null = stub tab

  const _TabSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.branchIndex,
  });
}

class AppNavigation extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppNavigation({required this.navigationShell, super.key});

  @override
  State<AppNavigation> createState() => _AppNavigationState();
}

class _AppNavigationState extends State<AppNavigation> {
  int _selectedVisualIndex = 0;

  static const List<_TabSpec> _tabs = [
    _TabSpec(
      label: 'Início',
      icon: 'home_outlined',
      selectedIcon: 'home',
      branchIndex: 0,
    ),
    _TabSpec(
      label: 'Músicas',
      icon: 'library_music_outlined',
      selectedIcon: 'library_music',
      branchIndex: 1,
    ),
    _TabSpec(
      label: 'Criar',
      icon: 'add_circle_outline',
      selectedIcon: 'add_circle',
      branchIndex: null, // stub — navigates via push
    ),
    _TabSpec(
      label: 'Mídia',
      icon: 'videocam_outlined',
      selectedIcon: 'videocam',
      branchIndex: null, // stub — navigates via push
    ),
    _TabSpec(
      label: 'Filme',
      icon: 'movie_outlined',
      selectedIcon: 'movie',
      branchIndex: null, // stub — navigates via push
    ),
    _TabSpec(
      label: 'Perfil',
      icon: 'person_outline',
      selectedIcon: 'person',
      branchIndex: null, // stub
    ),
  ];

  void _onTabTap(BuildContext context, int visualIndex) {
    final tab = _tabs[visualIndex];

    // Stub tab — silent ignore
    if (tab.branchIndex == null) {
      if (visualIndex == 2) {
        // Criar — navigate to story submission
        context.push('/story-submission-screen');
      } else if (visualIndex == 3) {
        // Mídia Marketing
        context.push('/midia-marketing-screen');
      } else if (visualIndex == 4) {
        // Filme da Sua História
        context.push('/filme-historia-screen');
      } else if (visualIndex == 5) {
        // Perfil/Settings
        context.push('/settings-screen');
      }
      return;
    }

    setState(() => _selectedVisualIndex = visualIndex);
    widget.navigationShell.goBranch(
      tab.branchIndex!,
      initialLocation: tab.branchIndex == widget.navigationShell.currentIndex,
    );
  }

  @override
  void didUpdateWidget(AppNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync visual index with shell
    for (int i = 0; i < _tabs.length; i++) {
      if (_tabs[i].branchIndex == widget.navigationShell.currentIndex) {
        _selectedVisualIndex = i;
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // V2 Floating Pill — NOT inside standard bottomNavigationBar slot visually
    // but placed as bottomNavigationBar with transparent background + margin trick
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withAlpha(38),
              blurRadius: 24,
              offset: const Offset(0, 8),
              spreadRadius: 0,
            ),
            BoxShadow(
              color: Colors.black.withAlpha(20),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(_tabs.length, (index) {
            final tab = _tabs[index];
            final isActive = _selectedVisualIndex == index;
            final isStub = tab.branchIndex == null && index != 2;

            return GestureDetector(
              onTap: () => _onTabTap(context, index),
              behavior: HitTestBehavior.opaque,
              child: Opacity(
                opacity: isStub ? 0.4 : 1.0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppTheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomIconWidget(
                        iconName: isActive ? tab.selectedIcon : tab.icon,
                        color: isActive
                            ? AppTheme.primary
                            : const Color(0xFF9CA3AF),
                        size: 22,
                      ),
                      const SizedBox(height: 2),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: isActive
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: isActive
                              ? AppTheme.primary
                              : const Color(0xFF9CA3AF),
                          fontFamily: 'Outfit',
                        ),
                        child: Text(tab.label),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
