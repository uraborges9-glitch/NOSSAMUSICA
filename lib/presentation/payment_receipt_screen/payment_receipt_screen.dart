import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';

class PaymentReceiptScreen extends StatefulWidget {
  const PaymentReceiptScreen({super.key});

  @override
  State<PaymentReceiptScreen> createState() => _PaymentReceiptScreenState();
}

class _PaymentReceiptScreenState extends State<PaymentReceiptScreen> {
  final _client = Supabase.instance.client;
  List<Map<String, dynamic>> _purchases = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPurchases();
  }

  Future<void> _loadPurchases() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final user = _client.auth.currentUser;
      if (user == null) {
        setState(() {
          _isLoading = false;
          _error = 'Faça login para ver seu histórico de compras.';
        });
        return;
      }

      final data = await _client
          .from('credit_purchases')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      setState(() {
        _purchases = List<Map<String, dynamic>>.from(data as List);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = 'Erro ao carregar compras: $e';
      });
    }
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '—';
    try {
      final dt = DateTime.parse(dateStr).toLocal();
      return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return dateStr;
    }
  }

  String _formatPrice(dynamic price) {
    if (price == null) return 'R\$ 0,00';
    final val = double.tryParse(price.toString()) ?? 0.0;
    return 'R\$ ${val.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'succeeded':
        return AppTheme.success;
      case 'failed':
        return AppTheme.error;
      case 'refunded':
        return AppTheme.warning;
      default:
        return const Color(0xFF6B7280);
    }
  }

  String _statusLabel(String? status) {
    switch (status) {
      case 'succeeded':
        return 'Aprovado';
      case 'failed':
        return 'Falhou';
      case 'refunded':
        return 'Reembolsado';
      case 'pending':
        return 'Pendente';
      default:
        return status ?? '—';
    }
  }

  String _statusIcon(String? status) {
    switch (status) {
      case 'succeeded':
        return 'check_circle';
      case 'failed':
        return 'cancel';
      case 'refunded':
        return 'replay';
      default:
        return 'schedule';
    }
  }

  void _copyReceiptId(String id) {
    Clipboard.setData(ClipboardData(text: id));
    Fluttertoast.showToast(
      msg: 'ID copiado!',
      backgroundColor: AppTheme.primary,
      textColor: Colors.white,
    );
  }

  void _shareReceipt(Map<String, dynamic> purchase) {
    final id = (purchase['id'] as String? ?? '').substring(0, 8).toUpperCase();
    final credits = purchase['credits_amount'] ?? 0;
    final price = _formatPrice(purchase['price_brl']);
    final date = _formatDate(purchase['created_at'] as String?);
    final status = _statusLabel(purchase['payment_status'] as String?);

    final text =
        '🎵 NossaMusica — Recibo de Compra\n\n'
        'ID: #$id\n'
        'Créditos: $credits\n'
        'Valor: $price\n'
        'Data: $date\n'
        'Status: $status';

    Clipboard.setData(ClipboardData(text: text));
    Fluttertoast.showToast(
      msg: 'Recibo copiado para a área de transferência!',
      backgroundColor: AppTheme.success,
      textColor: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
            onTap: () => context.pop(),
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recibos de Pagamento',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'Histórico de compras de créditos',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: Colors.white.withAlpha(204),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _loadPurchases,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(51),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: CustomIconWidget(
                  iconName: 'refresh',
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.primary),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CustomIconWidget(
                iconName: 'error_outline',
                color: AppTheme.error,
                size: 48,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadPurchases,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    if (_purchases.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppTheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: CustomIconWidget(
                    iconName: 'receipt_long',
                    color: AppTheme.primary,
                    size: 36,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Nenhuma compra ainda',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1C1917),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Suas compras de créditos aparecerão aqui após a confirmação do pagamento.',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPurchases,
      color: AppTheme.primary,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _purchases.length,
        itemBuilder: (context, index) => _buildReceiptCard(_purchases[index]),
      ),
    );
  }

  Widget _buildReceiptCard(Map<String, dynamic> purchase) {
    final id = purchase['id'] as String? ?? '';
    final shortId = id.length >= 8
        ? id.substring(0, 8).toUpperCase()
        : id.toUpperCase();
    final credits = purchase['credits_amount'] as int? ?? 0;
    final price = _formatPrice(purchase['price_brl']);
    final date = _formatDate(purchase['created_at'] as String?);
    final status = purchase['payment_status'] as String?;
    final statusColor = _statusColor(status);
    final statusLabel = _statusLabel(status);
    final statusIcon = _statusIcon(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
      child: Column(
        children: [
          // Header row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceVariantLight,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const CustomIconWidget(
                    iconName: 'receipt',
                    color: AppTheme.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recibo #$shortId',
                        style: GoogleFonts.outfit(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1C1917),
                        ),
                      ),
                      Text(
                        date,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: const Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(26),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: statusColor.withAlpha(77)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomIconWidget(
                        iconName: statusIcon,
                        color: statusColor,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        statusLabel,
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Details
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow(
                  icon: 'stars',
                  label: 'Créditos',
                  value: '$credits créditos',
                  valueColor: AppTheme.primary,
                ),
                const SizedBox(height: 10),
                _buildDetailRow(
                  icon: 'attach_money',
                  label: 'Valor pago',
                  value: price,
                  valueColor: AppTheme.success,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: AppTheme.outlineLight),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ID: ${id.length > 16 ? '${id.substring(0, 16)}...' : id}',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          color: const Color(0xFF9CA3AF),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildActionButton(
                      icon: 'content_copy',
                      label: 'Copiar ID',
                      onTap: () => _copyReceiptId(id),
                    ),
                    const SizedBox(width: 8),
                    _buildActionButton(
                      icon: 'share',
                      label: 'Compartilhar',
                      onTap: () => _shareReceipt(purchase),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required String icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        CustomIconWidget(
          iconName: icon,
          color: const Color(0xFF9CA3AF),
          size: 16,
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 13,
            color: const Color(0xFF6B7280),
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: valueColor ?? const Color(0xFF1C1917),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.primaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomIconWidget(iconName: icon, color: AppTheme.primary, size: 13),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
