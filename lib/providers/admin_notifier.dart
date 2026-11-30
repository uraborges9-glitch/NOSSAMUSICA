import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AdminState {
  final bool isBypassEnabled;
  final bool isAdminUnlocked;

  const AdminState({
    this.isBypassEnabled = false,
    this.isAdminUnlocked = false,
  });

  AdminState copyWith({bool? isBypassEnabled, bool? isAdminUnlocked}) {
    return AdminState(
      isBypassEnabled: isBypassEnabled ?? this.isBypassEnabled,
      isAdminUnlocked: isAdminUnlocked ?? this.isAdminUnlocked,
    );
  }
}

class AdminNotifier extends StateNotifier<AdminState> {
  static const _bypassKey = 'admin_bypass_enabled';
  static const _unlockedKey = 'admin_unlocked';

  AdminNotifier() : super(const AdminState()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final bypass = prefs.getBool(_bypassKey) ?? false;
    final unlocked = prefs.getBool(_unlockedKey) ?? false;
    state = AdminState(isBypassEnabled: bypass, isAdminUnlocked: unlocked);
  }

  /// Unlocks admin mode (called after successful email/password login).
  Future<void> unlock() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_unlockedKey, true);
    state = state.copyWith(isAdminUnlocked: true);
  }

  Future<void> lock() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_unlockedKey, false);
    await prefs.setBool(_bypassKey, false);
    state = const AdminState(isBypassEnabled: false, isAdminUnlocked: false);
  }

  Future<void> setBypass(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bypassKey, enabled);
    state = state.copyWith(isBypassEnabled: enabled);
  }
}

final adminProvider = StateNotifierProvider<AdminNotifier, AdminState>(
  (ref) => AdminNotifier(),
);
