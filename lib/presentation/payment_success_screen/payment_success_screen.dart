import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/plan_notifier.dart';
import '../../services/stripe_service.dart';
import '../../services/ventura_offer.dart';
import '../../theme/app_theme.dart';
import '../../widgets/referral_invite_dialog.dart';

/// Landing page for Stripe Checkout success:
/// https://nossamusica.app.br/sucesso?session_id={CHECKOUT_SESSION_ID}
/// Confirms the payment server-side (no user JWT required) and shows the result.
class PaymentSuccessScreen extends ConsumerStatefulWidget {
  final String? sessionId;

  const PaymentSuccessScreen({super.key, this.sessionId});

  @override
  ConsumerState<PaymentSuccessScreen> createState() =>
      _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends ConsumerState<PaymentSuccessScreen> {
  bool _isLoading = true;
  bool _success = false;
  int _creditsAdded = 0;
  String _packageKind = 'credits';
  String? _error;

  @override
  void initState() {
    super.initState();
    _confirm();
  }

  Future<void> _applyPurchase(String sessionId, String kind) async {
    // Idempotente: aplica cada sessão uma única vez neste dispositivo.
    final prefs = await SharedPreferences.getInstance();
    final key = 'applied_session_$sessionId';
    if (prefs.getBool(key) == true) return;
    final notifier = ref.read(planProvider.notifier);
    if (kind == 'plan_monthly') {
      await notifier.activatePlan(PlanType.monthly);
    } else if (kind == 'plan_annual') {
      await notifier.activatePlan(PlanType.annual);
    } else if (kind == 'audio_download') {
      await notifier.addAudioCredit(1);
    } else if (kind == 'video_single') {
      await notifier.addVideoCredit(1);
    }
    if (kind == 'audio_download' || kind == 'video_single') {
      await VenturaOffer.markProductionPurchased();
    }
    await prefs.setBool(key, true);
  }

  Future<void> _confirm() async {
    final sessionId = widget.sessionId;
    if (sessionId == null || sessionId.isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'Sessão de pagamento não encontrada.';
      });
      return;
    }
    try {
      final data = await StripeService.instance.confirmPayment(sessionId);
      final ok = data['success'] == true;
      final kind = (data['packageKind'] as String?) ?? 'credits';
      if (ok) await _applyPurchase(sessionId, kind);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _success = ok;
        _packageKind = kind;
        _creditsAdded = (data['creditsAdded'] as num?)?.toInt() ?? 0;
        if (!_success) {
          _error =
              'Pagamento ainda não confirmado (${data['status'] ?? 'pendente'}).';
        }
      });
      // Convite opcional: subdomínio exclusivo ao assinar o streaming.
      if (ok && (kind == 'plan_monthly' || kind == 'plan_annual')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) showReferralInviteDialog(context);
        });
      }
    } catch (e) {
      debugPrint('PaymentSuccessScreen confirm error: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _goNext() {
    final loggedIn = Supabase.instance.client.auth.currentUser != null;
    context.go(loggedIn ? '/home-screen' : '/');
  }

  bool get _showsVenturaOffer =>
      _packageKind == 'plan_annual' ||
      _packageKind == 'audio_download' ||
      _packageKind == 'video_single';

  String get _successMessage {
    switch (_packageKind) {
      case 'plan_monthly':
        return 'Streaming Exclusivo ativo: 7 dias grátis e depois R\$ 6,99/mês.';
      case 'plan_annual':
        return 'Streaming Exclusivo anual ativo (R\$ 5,99/mês).';
      case 'audio_download':
        return 'Áudio completo liberado. Você já pode baixar sua música.';
      case 'video_single':
        return 'Vídeo liberado para download. Baixe pela tela do vídeo.';
      default:
        return _creditsAdded > 0
            ? '$_creditsAdded créditos adicionados à sua conta.'
            : 'Seus créditos já estão disponíveis.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _isLoading
                ? const CircularProgressIndicator()
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _success ? Icons.check_circle : Icons.error_outline,
                        size: 72,
                        color: _success ? Colors.green : Colors.redAccent,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _success
                            ? 'Pagamento confirmado!'
                            : 'Não foi possível confirmar',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _success
                            ? _successMessage
                            : (_error ?? 'Tente novamente em instantes.'),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (_success && _showsVenturaOffer) ...[
                        OutlinedButton.icon(
                          onPressed: () => context.go('/ventura-chat-screen'),
                          icon: const Icon(Icons.local_offer_outlined),
                          label: const Text(
                            'Ver minha oferta de perfume com a Ventura IA',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      ElevatedButton(
                        onPressed: _goNext,
                        child: const Text('Continuar'),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
