import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const int kCreditCostPerLyrics = 10;
const int kCreditCostPerAudio = 150;

const int kPackage800Credits = 800;
const double kPackage800Price = 160.0;

const int kPackage3000Credits = 3000;
const double kPackage3000Price = 330.0;

class CreditsState {
  final int balance;
  final bool isLoading;

  const CreditsState({this.balance = 0, this.isLoading = false});

  CreditsState copyWith({int? balance, bool? isLoading}) {
    return CreditsState(
      balance: balance ?? this.balance,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class CreditsNotifier extends StateNotifier<CreditsState> {
  static const _key = 'user_credits_balance';

  CreditsNotifier() : super(const CreditsState(isLoading: true)) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final balance = prefs.getInt(_key) ?? 50; // 50 free credits on first launch
    state = CreditsState(balance: balance);
  }

  Future<void> _save(int balance) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, balance);
  }

  /// Returns true if deduction succeeded, false if insufficient credits.
  Future<bool> deduct(int amount) async {
    if (state.balance < amount) return false;
    final newBalance = state.balance - amount;
    state = state.copyWith(balance: newBalance);
    await _save(newBalance);
    return true;
  }

  Future<void> add(int amount) async {
    final newBalance = state.balance + amount;
    state = state.copyWith(balance: newBalance);
    await _save(newBalance);
  }

  bool canAfford(int amount) => state.balance >= amount;
}

final creditsProvider = StateNotifierProvider<CreditsNotifier, CreditsState>(
  (ref) => CreditsNotifier(),
);
