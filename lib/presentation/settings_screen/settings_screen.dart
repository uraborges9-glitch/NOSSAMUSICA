import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../providers/credits_notifier.dart';
import '../../providers/plan_notifier.dart';
import '../../services/stripe_service.dart';
import '../../widgets/plan_checkout_dialog.dart';
import '../../widgets/terms_of_use_content.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _geminiKeyController = TextEditingController();
  final _openAiKeyController = TextEditingController();
  bool _geminiObscure = true;
  bool _openAiObscure = true;
  bool _isSaving = false;
  bool _isPurchasing = false;

  static const _geminiKeyPref = 'user_gemini_api_key';
  static const _openAiKeyPref = 'user_openai_api_key';

  @override
  void initState() {
    super.initState();
    _loadSavedKeys();
  }

  Future<void> _loadSavedKeys() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _geminiKeyController.text = prefs.getString(_geminiKeyPref) ?? '';
      _openAiKeyController.text = prefs.getString(_openAiKeyPref) ?? '';
    });
  }

  Future<void> _saveKeys() async {
    setState(() => _isSaving = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_geminiKeyPref, _geminiKeyController.text.trim());
    await prefs.remove('user_elevenlabs_api_key');
    await prefs.setString(_openAiKeyPref, _openAiKeyController.text.trim());
    setState(() => _isSaving = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Configurações salvas com sucesso!',
            style: GoogleFonts.outfit(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  Future<void> _launchCheckout(String packageId) async {
    setState(() => _isPurchasing = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final launched = await StripeService.instance.launchCheckout(
        packageId: packageId,
        userId: user?.id,
        userEmail: user?.email,
      );
      if (!launched && mounted) {
        Fluttertoast.showToast(
          msg: 'Não foi possível abrir o checkout. Tente novamente.',
          backgroundColor: Colors.red,
        );
      }
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(
          msg:
              'Erro ao iniciar pagamento: ${e.toString().replaceFirst('Exception: ', '')}',
          backgroundColor: Colors.red,
          toastLength: Toast.LENGTH_LONG,
        );
      }
    } finally {
      if (mounted) setState(() => _isPurchasing = false);
    }
  }

  @override
  void dispose() {
    _geminiKeyController.dispose();
    _openAiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final creditsState = ref.watch(creditsProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.primary, Color(0xFF9F67F5)],
                ),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(51),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CustomIconWidget(
                          iconName: 'arrow_back_ios_new',
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Configurações',
                    style: GoogleFonts.outfit(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Credits section
                    _buildSectionHeader('Meus Créditos', Icons.bolt_rounded),
                    const SizedBox(height: 12),
                    _buildCreditsCard(creditsState),
                    const SizedBox(height: 24),

                    // API Keys section
                    _buildSectionHeader('Chaves de API', Icons.key_rounded),
                    const SizedBox(height: 4),
                    Text(
                      'Configure suas chaves de API para ativar as funcionalidades de IA.',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: const Color(0xFF9CA3AF),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Google Gemini API Key
                    _buildApiKeyField(
                      label: 'Google Gemini API Key',
                      hint: 'AIza...',
                      controller: _geminiKeyController,
                      obscure: _geminiObscure,
                      onToggleObscure: () =>
                          setState(() => _geminiObscure = !_geminiObscure),
                      icon: Icons.auto_awesome_rounded,
                      iconColor: const Color(0xFF4285F4),
                      description:
                          'Usada para estruturar narrativas e contexto visual. Obtenha em: aistudio.google.com',
                    ),
                    const SizedBox(height: 16),

                    // OpenAI API Key
                    _buildApiKeyField(
                      label: 'OpenAI API Key',
                      hint: 'sk-...',
                      controller: _openAiKeyController,
                      obscure: _openAiObscure,
                      onToggleObscure: () =>
                          setState(() => _openAiObscure = !_openAiObscure),
                      icon: Icons.psychology_rounded,
                      iconColor: const Color(0xFF10A37F),
                      description:
                          'Usada para geração de letras personalizadas. Obtenha em: platform.openai.com',
                    ),
                    const SizedBox(height: 28),

                    // Save button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _isSaving ? null : _saveKeys,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : Text(
                                'Salvar Configurações',
                                style: GoogleFonts.outfit(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Credit packages info
                    _buildSectionHeader(
                      'Pacotes de Créditos',
                      Icons.shopping_bag_rounded,
                    ),
                    const SizedBox(height: 12),
                    _buildPackageInfo(
                      credits: kPackage800Credits,
                      price: kPackage800Price,
                    ),
                    const SizedBox(height: 10),
                    _buildPackageInfo(
                      credits: kPackage3000Credits,
                      price: kPackage3000Price,
                      isPopular: true,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9F5FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.primary.withAlpha(40),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: AppTheme.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Cada 1:30 min de vídeo gerado consome 150 créditos.',
                              style: GoogleFonts.outfit(
                                fontSize: 12,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Plan & video section
                    _buildSectionHeader(
                      'Meu Plano',
                      Icons.workspace_premium_rounded,
                    ),
                    const SizedBox(height: 12),
                    _buildPlanCard(),
                    const SizedBox(height: 24),

                    // Terms of Use section
                    _buildSectionHeader('Termos de Uso', Icons.gavel_rounded),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.outlineLight),
                      ),
                      child: const TermsOfUseContent(),
                    ),
                    const SizedBox(height: 32),

                    // Payment Receipts section
                    _buildSectionHeader(
                      'Compras & Recibos',
                      Icons.receipt_long_rounded,
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => context.push('/payment-receipt-screen'),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppTheme.outlineLight),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(8),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const CustomIconWidget(
                                iconName: 'receipt',
                                color: AppTheme.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Histórico de Compras',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF1C1917),
                                    ),
                                  ),
                                  Text(
                                    'Ver e baixar recibos de pagamento',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      color: const Color(0xFF6B7280),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const CustomIconWidget(
                              iconName: 'arrow_forward_ios',
                              color: Color(0xFF9CA3AF),
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Admin Panel section
                    _buildSectionHeader(
                      'Administrador',
                      Icons.admin_panel_settings_rounded,
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => context.push('/admin-panel-screen'),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF1C1917), Color(0xFF3B0764)],
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(30),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.shield_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Painel Admin',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    'Bypass de cobrança e controles do sistema',
                                    style: GoogleFonts.outfit(
                                      fontSize: 12,
                                      color: Colors.white.withAlpha(180),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: Colors.white,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanCard() {
    final plan = ref.watch(planProvider);
    final planLabel = switch (plan.plan) {
      PlanType.monthly =>
        'Streaming · ${formatBrl(kStreamingMonthlyPrice)}/mês',
      PlanType.annual =>
        'Streaming anual · ${formatBrl(kStreamingAnnualMonthlyPrice)}/mês',
      PlanType.none => 'Sem assinatura de streaming',
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.outlineLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            planLabel,
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            plan.hasActivePlan
                ? 'Streaming Exclusivo ativo: ouça o feed vertical do artista Urassaborges.'
                : 'Streaming Exclusivo: $kStreamingTrialDays dias grátis (cartão obrigatório), depois ${formatBrl(kStreamingMonthlyPrice)}/mês ou ${formatBrl(kStreamingAnnualMonthlyPrice)}/mês no anual.',
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: const Color(0xFF6B7280),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Criação sob demanda (independente): áudios completos ${plan.audioCredits} · ${formatBrl(kAudioDownloadPrice)} cada. Downloads de vídeo liberados ${plan.videoCredits} · ${formatBrl(kVideoDownloadPrice)} cada (exige assinatura ativa).',
            style: GoogleFonts.outfit(
              fontSize: 12,
              color: const Color(0xFF6B7280),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const PlanCheckoutDialog(),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                  ),
                  child: Text(
                    plan.hasActivePlan ? 'Alterar plano' : 'Assinar streaming',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) =>
                        const PlanCheckoutDialog(mode: PlanCheckoutMode.video),
                  ),
                  child: Text(
                    'Comprar vídeo',
                    style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1C1917),
          ),
        ),
      ],
    );
  }

  Widget _buildCreditsCard(CreditsState state) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withAlpha(50),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(40),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saldo de Créditos',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.white.withAlpha(204),
                  ),
                ),
                Text(
                  state.isLoading ? '...' : '${state.balance} créditos',
                  style: GoogleFonts.outfit(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _isPurchasing ? null : () => _showPurchaseOptions(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: _isPurchasing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primary,
                      ),
                    )
                  : Text(
                      'Comprar',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPurchaseOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Comprar Créditos',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Escolha um pacote para continuar gerando músicas.',
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 20),
            _buildCheckoutPackageCard(
              ctx: ctx,
              credits: kPackage800Credits,
              price: kPackage800Price,
              packageId: 'pkg_800',
            ),
            const SizedBox(height: 12),
            _buildCheckoutPackageCard(
              ctx: ctx,
              credits: kPackage3000Credits,
              price: kPackage3000Price,
              packageId: 'pkg_3000',
              isPopular: true,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckoutPackageCard({
    required BuildContext ctx,
    required int credits,
    required double price,
    required String packageId,
    bool isPopular = false,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.of(ctx).pop();
        _launchCheckout(packageId);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          gradient: isPopular
              ? const LinearGradient(
                  colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                )
              : null,
          color: isPopular ? null : const Color(0xFFF9F5FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isPopular
                ? Colors.transparent
                : AppTheme.primary.withAlpha(60),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.bolt_rounded,
              color: isPopular ? Colors.white : AppTheme.primary,
              size: 24,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$credits créditos',
                    style: GoogleFonts.outfit(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isPopular ? Colors.white : const Color(0xFF1C1917),
                    ),
                  ),
                  if (isPopular)
                    Text(
                      'Mais popular · melhor custo-benefício',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.white.withAlpha(204),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isPopular
                    ? Colors.white.withAlpha(40)
                    : AppTheme.primary.withAlpha(20),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'R\$ ${price.toStringAsFixed(0)}',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isPopular ? Colors.white : AppTheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildApiKeyField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback onToggleObscure,
    required IconData icon,
    required Color iconColor,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1C1917),
                  ),
                ),
              ),
              if (controller.text.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Configurada',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF16A34A),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            obscureText: obscure,
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF1C1917),
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFF9CA3AF),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.withAlpha(50)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.withAlpha(50)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppTheme.primary),
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      obscure
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18,
                      color: const Color(0xFF9CA3AF),
                    ),
                    onPressed: onToggleObscure,
                  ),
                  if (controller.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(
                        Icons.copy_outlined,
                        size: 16,
                        color: Color(0xFF9CA3AF),
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: controller.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Copiado!',
                              style: GoogleFonts.outfit(),
                            ),
                            duration: const Duration(seconds: 1),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: GoogleFonts.outfit(
              fontSize: 11,
              color: const Color(0xFF9CA3AF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackageInfo({
    required int credits,
    required double price,
    bool isPopular = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isPopular ? const Color(0xFFF9F5FF) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPopular
              ? AppTheme.primary.withAlpha(80)
              : Colors.grey.withAlpha(40),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.bolt_rounded,
            color: isPopular ? AppTheme.primary : const Color(0xFF6B7280),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$credits créditos',
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1C1917),
                  ),
                ),
                if (isPopular)
                  Text(
                    'Mais popular',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: AppTheme.primary,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            'R\$ ${price.toStringAsFixed(0)}',
            style: GoogleFonts.outfit(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: isPopular ? AppTheme.primary : const Color(0xFF1C1917),
            ),
          ),
        ],
      ),
    );
  }
}
