import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/credits_notifier.dart';
import '../theme/app_theme.dart';
import '../services/stripe_service.dart';

class InsufficientCreditsDialog extends ConsumerWidget {
  final int requiredCredits;
  final VoidCallback? onPurchase;

  const InsufficientCreditsDialog({
    super.key,
    required this.requiredCredits,
    this.onPurchase,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final credits = ref.watch(creditsProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.stars_rounded,
                color: Colors.white,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Créditos Insuficientes',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1C1917),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Você precisa de $requiredCredits créditos para continuar.\nSeu saldo atual: ${credits.balance} créditos.',
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFF6B7280),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            // Package options
            _PackageCard(
              credits: kPackage800Credits,
              price: kPackage800Price,
              packageId: 'pkg_800',
              onTap: () {
                Navigator.of(context).pop();
                onPurchase?.call();
              },
            ),
            const SizedBox(height: 10),
            _PackageCard(
              credits: kPackage3000Credits,
              price: kPackage3000Price,
              packageId: 'pkg_3000',
              isPopular: true,
              onTap: () {
                Navigator.of(context).pop();
                onPurchase?.call();
              },
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Agora não',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: const Color(0xFF9CA3AF),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackageCard extends StatefulWidget {
  final int credits;
  final double price;
  final String packageId;
  final bool isPopular;
  final VoidCallback onTap;

  const _PackageCard({
    required this.credits,
    required this.price,
    required this.packageId,
    required this.onTap,
    this.isPopular = false,
  });

  @override
  State<_PackageCard> createState() => _PackageCardState();
}

class _PackageCardState extends State<_PackageCard> {
  bool _isLoading = false;

  Future<void> _handlePurchase() async {
    // Show customer info form before launching checkout
    final customerInfo = await showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const _CustomerInfoDialog(),
    );

    if (customerInfo == null) return; // User cancelled

    setState(() => _isLoading = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final launched = await StripeService.instance.launchCheckout(
        packageId: widget.packageId,
        userId: user?.id,
        userEmail: customerInfo['email']?.isNotEmpty == true
            ? customerInfo['email']
            : user?.email,
        userName: customerInfo['name'],
        userPhone: customerInfo['phone'],
      );
      if (launched) {
        widget.onTap();
      } else {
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _isLoading ? null : _handlePurchase,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: widget.isPopular
              ? const LinearGradient(
                  colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                )
              : null,
          color: widget.isPopular ? null : const Color(0xFFF9F5FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.isPopular
                ? Colors.transparent
                : AppTheme.primary.withAlpha(51),
          ),
        ),
        child: Row(
          children: [
            _isLoading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: widget.isPopular ? Colors.white : AppTheme.primary,
                    ),
                  )
                : Icon(
                    Icons.bolt_rounded,
                    color: widget.isPopular ? Colors.white : AppTheme.primary,
                    size: 22,
                  ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${widget.credits} créditos',
                    style: GoogleFonts.outfit(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: widget.isPopular
                          ? Colors.white
                          : const Color(0xFF1C1917),
                    ),
                  ),
                  if (widget.isPopular)
                    Text(
                      'Mais popular · melhor custo-benefício',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: Colors.white.withAlpha(204),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.isPopular)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(51),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'R\$ ${widget.price.toStringAsFixed(0)}',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              )
            else
              Text(
                'R\$ ${widget.price.toStringAsFixed(0)}',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Dialog to collect required customer info before Stripe checkout
class _CustomerInfoDialog extends StatefulWidget {
  const _CustomerInfoDialog();

  @override
  State<_CustomerInfoDialog> createState() => _CustomerInfoDialogState();
}

class _CustomerInfoDialogState extends State<_CustomerInfoDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Pre-fill email from current user
    final user = Supabase.instance.client.auth.currentUser;
    if (user?.email != null) {
      _emailController.text = user!.email!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF6C47FF), Color(0xFF9F67F5)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dados do Comprador',
                          style: GoogleFonts.outfit(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1C1917),
                          ),
                        ),
                        Text(
                          'Obrigatório para o pagamento',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            color: const Color(0xFF9CA3AF),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildField(
                controller: _nameController,
                label: 'Nome completo *',
                hint: 'Seu nome completo',
                icon: Icons.badge_outlined,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nome é obrigatório'
                    : null,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _emailController,
                label: 'E-mail *',
                hint: 'seu@email.com',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'E-mail é obrigatório';
                  }
                  if (!v.contains('@')) return 'E-mail inválido';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _phoneController,
                label: 'Telefone *',
                hint: '(11) 99999-9999',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Telefone é obrigatório'
                    : null,
              ),
              const SizedBox(height: 12),
              _buildField(
                controller: _addressController,
                label: 'Endereço *',
                hint: 'Rua, número, cidade, estado',
                icon: Icons.location_on_outlined,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Endereço é obrigatório'
                    : null,
              ),
              const SizedBox(height: 8),
              Text(
                '* Campos obrigatórios para processamento do pagamento',
                style: GoogleFonts.outfit(
                  fontSize: 10,
                  color: const Color(0xFF9CA3AF),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE5E7EB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        'Cancelar',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: Text(
                        'Continuar',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF374151),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          style: GoogleFonts.outfit(
            fontSize: 14,
            color: const Color(0xFF1C1917),
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF9CA3AF),
            ),
            prefixIcon: Icon(icon, size: 18, color: AppTheme.primary),
            filled: true,
            fillColor: const Color(0xFFF9FAFB),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }
}
