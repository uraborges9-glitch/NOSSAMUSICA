import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/plan_notifier.dart';
import '../services/stripe_service.dart';
import '../theme/app_theme.dart';
import './terms_of_use_content.dart';

enum PlanCheckoutMode { subscription, video, audio }

/// Checkout do Streaming Exclusivo (mensal / anual) ou dos serviços avulsos
/// (download de áudio completo e vídeo).
class PlanCheckoutDialog extends ConsumerStatefulWidget {
  final PlanCheckoutMode mode;
  final String? reason;

  const PlanCheckoutDialog({
    super.key,
    this.mode = PlanCheckoutMode.subscription,
    this.reason,
  });

  @override
  ConsumerState<PlanCheckoutDialog> createState() => _PlanCheckoutDialogState();
}

class _PlanCheckoutDialogState extends ConsumerState<PlanCheckoutDialog> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _accepted = false;
  String? _loadingPackage;
  bool _showTerms = false;

  @override
  void initState() {
    super.initState();
    final user = Supabase.instance.client.auth.currentUser;
    if (user?.email != null) _emailCtrl.text = user!.email!;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _buy(String packageId) async {
    if (!_accepted) {
      Fluttertoast.showToast(
        msg: 'Aceite os Termos de Uso para continuar.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    if (_nameCtrl.text.trim().isEmpty ||
        !_emailCtrl.text.contains('@') ||
        _phoneCtrl.text.trim().isEmpty) {
      Fluttertoast.showToast(
        msg: 'Preencha nome, e-mail e telefone.',
        backgroundColor: Colors.orange,
      );
      return;
    }
    setState(() => _loadingPackage = packageId);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final launched = await StripeService.instance.launchCheckout(
        packageId: packageId,
        userId: user?.id,
        userEmail: _emailCtrl.text.trim(),
        userName: _nameCtrl.text.trim(),
        userPhone: _phoneCtrl.text.trim(),
      );
      if (launched && mounted) {
        Navigator.of(context).pop();
      } else if (!launched) {
        Fluttertoast.showToast(
          msg: 'Não foi possível abrir o checkout. Tente novamente.',
          backgroundColor: Colors.red,
        );
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg:
            'Erro ao iniciar pagamento: ${e.toString().replaceFirst('Exception: ', '')}',
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    } finally {
      if (mounted) setState(() => _loadingPackage = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = widget.mode == PlanCheckoutMode.video;
    final isAudio = widget.mode == PlanCheckoutMode.audio;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isVideo
                  ? 'Download do vídeo'
                  : isAudio
                  ? 'Áudio completo'
                  : 'Streaming Exclusivo',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.reason ??
                  (isVideo
                      ? 'Para baixar o vídeo e levar com você é preciso ter assinatura ativa no Streaming Nossa Música e pagar ${formatBrl(kVideoDownloadPrice)} avulsos.'
                      : isAudio
                      ? 'Você ouviu a prévia de $kAudioPreviewSeconds segundos. Pague para liberar o áudio completo e o download.'
                      : 'Ouça o feed vertical do artista Urassaborges. $kStreamingTrialDays dias grátis (cartão obrigatório) e cancele quando quiser.'),
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: const Color(0xFF6B7280),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            if (isVideo)
              _OptionCard(
                title: 'Download do vídeo',
                subtitle: 'Exige assinatura ativa no streaming',
                price: formatBrl(kVideoDownloadPrice),
                loading: _loadingPackage == 'video_single',
                onTap: () => _buy('video_single'),
              )
            else if (isAudio)
              _OptionCard(
                title: 'Áudio completo + download',
                subtitle: 'Libera a música inteira em MP3',
                price: formatBrl(kAudioDownloadPrice),
                loading: _loadingPackage == 'audio_download',
                onTap: () => _buy('audio_download'),
              )
            else ...[
              _OptionCard(
                title: 'Mensal',
                subtitle:
                    '$kStreamingTrialDays dias grátis · cartão obrigatório',
                price: '${formatBrl(kStreamingMonthlyPrice)}/mês',
                loading: _loadingPackage == 'plan_monthly',
                onTap: () => _buy('plan_monthly'),
              ),
              const SizedBox(height: 10),
              _OptionCard(
                title: 'Anual antecipado',
                subtitle:
                    'Cobrado antecipadamente (${formatBrl(kStreamingAnnualTotalPrice)}) · cartão ou Pix',
                price: '${formatBrl(kStreamingAnnualMonthlyPrice)}/mês',
                highlighted: true,
                loading: _loadingPackage == 'plan_annual',
                onTap: () => _buy('plan_annual'),
              ),
            ],
            const SizedBox(height: 14),
            _field(_nameCtrl, 'Nome completo', Icons.badge_outlined),
            const SizedBox(height: 8),
            _field(
              _emailCtrl,
              'E-mail',
              Icons.email_outlined,
              type: TextInputType.emailAddress,
            ),
            const SizedBox(height: 8),
            _field(
              _phoneCtrl,
              'Telefone',
              Icons.phone_outlined,
              type: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _accepted,
                    activeColor: AppTheme.primary,
                    onChanged: (v) => setState(() => _accepted = v ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _showTerms = !_showTerms),
                    child: Text(
                      'Li e aceito os Termos de Uso (toque para ${_showTerms ? 'ocultar' : 'ler'}).',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_showTerms) ...[
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF9FAFB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: const SingleChildScrollView(child: TermsOfUseContent()),
              ),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.center,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Agora não',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: const Color(0xFF9CA3AF),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    TextInputType? type,
  }) {
    return TextField(
      controller: c,
      keyboardType: type,
      style: GoogleFonts.outfit(fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppTheme.primary),
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String price;
  final bool highlighted;
  final bool loading;
  final VoidCallback onTap;

  const _OptionCard({
    required this.title,
    required this.subtitle,
    required this.price,
    required this.onTap,
    this.highlighted = false,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = highlighted ? Colors.white : const Color(0xFF1C1917);
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: highlighted
              ? const LinearGradient(
                  colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                )
              : null,
          color: highlighted ? null : const Color(0xFFF9F5FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highlighted
                ? Colors.transparent
                : AppTheme.primary.withAlpha(51),
          ),
        ),
        child: Row(
          children: [
            loading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: highlighted ? Colors.white : AppTheme.primary,
                    ),
                  )
                : Icon(
                    Icons.workspace_premium_rounded,
                    color: highlighted ? Colors.white : AppTheme.primary,
                    size: 22,
                  ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: highlighted
                          ? Colors.white.withAlpha(204)
                          : const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              price,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: highlighted ? Colors.white : AppTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
