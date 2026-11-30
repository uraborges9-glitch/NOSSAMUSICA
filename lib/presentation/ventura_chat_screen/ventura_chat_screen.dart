import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/chat_notifier.dart';
import '../../providers/plan_notifier.dart';
import '../../services/ventura_offer.dart';
import '../../theme/app_theme.dart';

class _Msg {
  final String role;
  final String text;
  const _Msg(this.role, this.text);
  bool get isUser => role == 'user';
}

class VenturaChatScreen extends ConsumerStatefulWidget {
  const VenturaChatScreen({super.key});

  @override
  ConsumerState<VenturaChatScreen> createState() => _VenturaChatScreenState();
}

class _VenturaChatScreenState extends ConsumerState<VenturaChatScreen> {
  static const _config = ChatConfig(
    provider: 'OPEN_AI',
    model: 'gpt-5.6-terra',
    streaming: false,
  );

  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  bool _ready = false;
  bool _eligible = false;
  String _reason = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final plan = ref.read(planProvider);
    final flag = await VenturaOffer.hasProductionPurchased();
    final annual = plan.plan == PlanType.annual;
    final credits = plan.audioCredits > 0 || plan.videoCredits > 0;
    final eligible = VenturaOffer.isEligible(
      hasAnnualPlan: annual,
      hasAudioOrVideoCredit: credits,
      productionFlag: flag,
    );
    if (!mounted) return;
    setState(() {
      _eligible = eligible;
      _reason = annual
          ? 'assinatura anual do streaming'
          : 'contratação avulsa de produção';
      _ready = true;
    });
    _ask(
      eligible
          ? 'Olá! Acabei de contratar e quero saber minha oferta especial.'
          : 'Olá! Quero conhecer a Ventura IA e as ofertas disponíveis.',
    );
  }

  List<Map<String, dynamic>> _payload() {
    return [
      {
        'role': 'system',
        'content': VenturaOffer.systemPrompt(
          eligible: _eligible,
          reason: _reason,
        ),
      },
      ..._messages.map((m) => {'role': m.role, 'content': m.text}),
    ];
  }

  // A primeira mensagem (índice 0) é interna e não aparece ao cliente.
  void _ask(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    setState(() => _messages.add(_Msg('user', clean)));
    _scrollDown();
    ref
        .read(chatNotifierProvider(_config).notifier)
        .sendMessage(_payload(), parameters: {'max_completion_tokens': 700});
  }

  void _send() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    _controller.clear();
    _ask(text);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _openMagazine() async {
    final email = Supabase.instance.client.auth.currentUser?.email;
    final uri = VenturaOffer.magazineUri(email: email);
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      Fluttertoast.showToast(
        msg: 'Não foi possível abrir o Magazine Ventura.',
        backgroundColor: Colors.red,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatNotifierProvider(_config));

    ref.listen<ChatState>(chatNotifierProvider(_config), (prev, next) {
      if (next.error != null && prev?.error != next.error) {
        Fluttertoast.showToast(
          msg: 'A Ventura IA não respondeu. Tente novamente.',
          backgroundColor: Colors.red,
        );
      }
      if (prev?.isLoading == true &&
          !next.isLoading &&
          next.error == null &&
          next.response.isNotEmpty) {
        setState(() => _messages.add(_Msg('assistant', next.response)));
        _scrollDown();
      }
    });

    final visible = _messages.length > 1 ? _messages.sublist(1) : _messages;
    final showTyping = chat.isLoading;

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home-screen'),
        ),
        title: Row(
          children: [
            const Icon(Icons.auto_awesome, size: 20),
            const SizedBox(width: 8),
            Text(
              'Ventura IA',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_ready) _buildOfferBanner(),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                itemCount: visible.length + (showTyping ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i >= visible.length) return _typingBubble();
                  return _bubble(visible[i]);
                },
              ),
            ),
            _buildInput(chat.isLoading),
          ],
        ),
      ),
    );
  }

  Widget _buildOfferBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _eligible ? const Color(0xFFFFF4E5) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _eligible ? const Color(0xFFF59E0B) : const Color(0xFFE7E5E4),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_offer_outlined,
            color: _eligible ? const Color(0xFFD97706) : Colors.grey,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _eligible
                  ? 'Oferta liberada: perfume com 10% de desconto no Magazine Ventura.'
                  : 'Assine o streaming anual ou contrate uma produção para liberar a oferta de perfume.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF1C1917),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(_Msg m) {
    final hasLink =
        !m.isUser && m.text.contains(VenturaOffer.linkMarker) && _eligible;
    final text = m.text.replaceAll(VenturaOffer.linkMarker, '').trim();
    return Align(
      alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: m.isUser ? AppTheme.primary : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: m.isUser
                ? null
                : Border.all(color: const Color(0xFFE7E5E4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  height: 1.4,
                  color: m.isUser ? Colors.white : const Color(0xFF1C1917),
                ),
              ),
              if (hasLink) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _openMagazine,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                    label: Text(
                      'Ir ao Magazine Ventura',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _typingBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE7E5E4)),
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _buildInput(bool loading) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE7E5E4))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              enabled: !loading,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: 'Fale com a Ventura IA...',
                filled: true,
                fillColor: AppTheme.backgroundLight,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            onPressed: loading ? null : _send,
            style: IconButton.styleFrom(backgroundColor: AppTheme.primary),
            icon: const Icon(Icons.send, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
