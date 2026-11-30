import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../providers/admin_notifier.dart';
import '../../providers/credits_notifier.dart';

// ─── Admin credentials (stored securely in env) ───────────────────────────
const String _kAdminEmail = 'admin@nossamusica.com';

class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen>
    with SingleTickerProviderStateMixin {
  // Login state
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _passwordObscure = true;
  bool _loginError = false;
  String _loginErrorMsg = '';
  bool _isLoggingIn = false;
  bool _isAdminLoggedIn = false;

  // Tab state
  late TabController _tabController;

  // Songs monitoring state
  List<Map<String, dynamic>> _allSongs = [];
  bool _isLoadingSongs = false;
  String? _songsError;

  static const _adminSessionKey = 'admin_session_active';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _checkExistingSession();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _checkExistingSession() async {
    final prefs = await SharedPreferences.getInstance();
    final active = prefs.getBool(_adminSessionKey) ?? false;
    if (active && mounted) {
      setState(() => _isAdminLoggedIn = true);
      _loadAllSongs();
    }
  }

  Future<void> _login() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _loginError = true;
        _loginErrorMsg = 'Preencha e-mail e senha.';
      });
      return;
    }

    setState(() {
      _isLoggingIn = true;
      _loginError = false;
    });

    try {
      // Authenticate via Supabase
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.user == null) {
        throw Exception('Credenciais inválidas.');
      }

      // Check if user has admin role
      final meta = response.user!.userMetadata;
      final appMeta = response.user!.appMetadata;
      final isAdmin = meta?['role'] == 'admin' || appMeta['role'] == 'admin';

      if (!isAdmin) {
        await Supabase.instance.client.auth.signOut();
        throw Exception(
          'Acesso negado. Esta conta não tem permissão de administrador.',
        );
      }

      // Persist admin session
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adminSessionKey, true);

      // Enable bypass by default for admin
      await ref.read(adminProvider.notifier).setBypass(true);

      if (mounted) {
        setState(() {
          _isAdminLoggedIn = true;
          _isLoggingIn = false;
        });
        _loadAllSongs();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoggingIn = false;
          _loginError = true;
          _loginErrorMsg = e
              .toString()
              .replaceFirst('Exception: ', '')
              .replaceFirst('AuthException: ', '');
        });
      }
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_adminSessionKey, false);
    await ref.read(adminProvider.notifier).lock();
    if (mounted) {
      setState(() {
        _isAdminLoggedIn = false;
        _emailController.clear();
        _passwordController.clear();
      });
    }
  }

  Future<void> _loadAllSongs() async {
    setState(() {
      _isLoadingSongs = true;
      _songsError = null;
    });
    try {
      final response = await Supabase.instance.client
          .from('generated_songs')
          .select('*')
          .order('created_at', ascending: false)
          .limit(100);

      if (mounted) {
        setState(() {
          _allSongs = List<Map<String, dynamic>>.from(response as List);
          _isLoadingSongs = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingSongs = false;
          _songsError = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _isAdminLoggedIn
                  ? _buildAdminContent()
                  : _buildLoginGate(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final adminState = ref.watch(adminProvider);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1C1917), Color(0xFF3B0764)],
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
                color: Colors.white.withAlpha(30),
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
          const CustomIconWidget(
            iconName: 'admin_panel_settings',
            color: Colors.white,
            size: 22,
          ),
          const SizedBox(width: 8),
          Text(
            'Painel Admin',
            style: GoogleFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          if (_isAdminLoggedIn) ...[
            if (adminState.isBypassEnabled)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withAlpha(51),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF16A34A).withAlpha(100),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.flash_on_rounded,
                      color: Color(0xFF86EFAC),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Bypass ON',
                      style: GoogleFonts.outfit(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF86EFAC),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _logout,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Sair',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── LOGIN GATE ──────────────────────────────────────────────────────────

  Widget _buildLoginGate() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1C1917), Color(0xFF3B0764)],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.lock_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Acesso Administrador',
            style: GoogleFonts.outfit(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Entre com suas credenciais de administrador para acessar o painel.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFF6B7280),
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),

          // Email field
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            onSubmitted: (_) => FocusScope.of(context).nextFocus(),
            decoration: InputDecoration(
              labelText: 'E-mail Admin',
              hintText: 'admin@nossamusica.com',
              prefixIcon: const Icon(
                Icons.email_rounded,
                color: AppTheme.primary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.primary, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Password field
          TextField(
            controller: _passwordController,
            obscureText: _passwordObscure,
            onSubmitted: (_) => _isLoggingIn ? null : _login(),
            decoration: InputDecoration(
              labelText: 'Senha',
              hintText: '••••••••',
              errorText: _loginError ? _loginErrorMsg : null,
              prefixIcon: const Icon(
                Icons.lock_rounded,
                color: AppTheme.primary,
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  _passwordObscure ? Icons.visibility_off : Icons.visibility,
                  color: const Color(0xFF9CA3AF),
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _passwordObscure = !_passwordObscure),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.primary, width: 2),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFEF4444)),
              ),
            ),
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _isLoggingIn ? null : _login,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1C1917),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              child: _isLoggingIn
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      'Entrar como Administrador',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFBBF24).withAlpha(100)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFD97706),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Use o e-mail e senha da conta administrador cadastrada no sistema.',
                    style: GoogleFonts.outfit(
                      fontSize: 12,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── ADMIN CONTENT ───────────────────────────────────────────────────────

  Widget _buildAdminContent() {
    return Column(
      children: [
        // Tab bar
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: const Color(0xFF1C1917),
            unselectedLabelColor: const Color(0xFF9CA3AF),
            indicatorColor: AppTheme.primary,
            labelStyle: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: GoogleFonts.outfit(fontSize: 13),
            tabs: const [
              Tab(text: 'Controles'),
              Tab(text: 'Músicas'),
              Tab(text: 'Créditos'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildControlsTab(),
              _buildSongsTab(),
              _buildCreditsTab(),
            ],
          ),
        ),
      ],
    );
  }

  // ─── CONTROLS TAB ────────────────────────────────────────────────────────

  Widget _buildControlsTab() {
    final adminState = ref.watch(adminProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status card
          Container(
            width: double.infinity,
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
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.shield_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Modo Administrador',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Você tem acesso total ao sistema.',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: Colors.white.withAlpha(180),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildSectionHeader('Bypass de Cobrança', Icons.money_off_rounded),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: adminState.isBypassEnabled
                    ? const Color(0xFF16A34A).withAlpha(100)
                    : const Color(0xFFE5E7EB),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(8),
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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: adminState.isBypassEnabled
                            ? const Color(0xFFDCFCE7)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        adminState.isBypassEnabled
                            ? Icons.check_circle_rounded
                            : Icons.money_off_rounded,
                        color: adminState.isBypassEnabled
                            ? const Color(0xFF16A34A)
                            : const Color(0xFF9CA3AF),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Isenção de Créditos',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1C1917),
                            ),
                          ),
                          Text(
                            adminState.isBypassEnabled
                                ? 'Ativo — gerações sem custo de créditos'
                                : 'Inativo — fluxo normal de cobrança',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: adminState.isBypassEnabled
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFF9CA3AF),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: adminState.isBypassEnabled,
                      onChanged: (val) =>
                          ref.read(adminProvider.notifier).setBypass(val),
                      activeThumbColor: const Color(0xFF16A34A),
                      activeTrackColor: const Color(0xFFDCFCE7),
                    ),
                  ],
                ),
                if (adminState.isBypassEnabled) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF86EFAC)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFF16A34A),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Músicas e narrações serão geradas sem descontar créditos.',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: const Color(0xFF16A34A),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),
          _buildSectionHeader(
            'Informações do Sistema',
            Icons.info_outline_rounded,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFBBF24).withAlpha(100)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow(
                  Icons.music_note_rounded,
                  'Geração de Letra',
                  'Gratuita (sem custo)',
                ),
                const SizedBox(height: 10),
                _buildInfoRow(
                  Icons.headphones_rounded,
                  'Geração de Música (Servidor GPU)',
                  adminState.isBypassEnabled
                      ? 'BYPASS ATIVO — sem desconto'
                      : 'Custa $kCreditCostPerAudio créditos',
                ),
                const SizedBox(height: 10),
                _buildInfoRow(
                  Icons.record_voice_over_rounded,
                  'Narração (Servidor GPU)',
                  adminState.isBypassEnabled
                      ? 'BYPASS ATIVO — sem desconto'
                      : 'Custa créditos',
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // ─── SONGS MONITORING TAB ────────────────────────────────────────────────

  Widget _buildSongsTab() {
    return Column(
      children: [
        // Refresh bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: const Color(0xFFF9FAFB),
          child: Row(
            children: [
              Text(
                '${_allSongs.length} músicas geradas',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF6B7280),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _isLoadingSongs ? null : _loadAllSongs,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _isLoadingSongs
                          ? const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.primary,
                              ),
                            )
                          : const Icon(
                              Icons.refresh_rounded,
                              color: AppTheme.primary,
                              size: 14,
                            ),
                      const SizedBox(width: 4),
                      Text(
                        'Atualizar',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: _isLoadingSongs
              ? const Center(child: CircularProgressIndicator())
              : _songsError != null
              ? _buildSongsError()
              : _allSongs.isEmpty
              ? _buildSongsEmpty()
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _allSongs.length,
                  itemBuilder: (context, index) {
                    return _buildSongCard(_allSongs[index]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSongCard(Map<String, dynamic> song) {
    final status = song['song_status'] as String? ?? 'generating';
    final title = song['song_title'] as String? ?? 'Música Gerada';
    final style = song['music_style'] as String? ?? '';
    final userEmail = song['user_email'] as String? ?? 'Usuário desconhecido';
    final isAdminBypass = song['is_admin_bypass'] as bool? ?? false;
    final creditsUsed = song['credits_used'] as int? ?? 0;
    final createdAt = song['created_at'] as String? ?? '';
    final audioUrl = song['audio_url'] as String?;

    Color statusColor;
    IconData statusIcon;
    String statusLabel;

    switch (status) {
      case 'completed':
        statusColor = const Color(0xFF16A34A);
        statusIcon = Icons.check_circle_rounded;
        statusLabel = 'Concluída';
        break;
      case 'failed':
        statusColor = const Color(0xFFEF4444);
        statusIcon = Icons.error_rounded;
        statusLabel = 'Falhou';
        break;
      default:
        statusColor = const Color(0xFFF59E0B);
        statusIcon = Icons.hourglass_top_rounded;
        statusLabel = 'Gerando...';
    }

    String formattedDate = '';
    try {
      final dt = DateTime.parse(createdAt).toLocal();
      formattedDate =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {}

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 6,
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.music_note_rounded,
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
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1C1917),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      style,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: const Color(0xFF9CA3AF),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, color: statusColor, size: 12),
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
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 13,
                color: Color(0xFF9CA3AF),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  userEmail,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: const Color(0xFF6B7280),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 13,
                color: Color(0xFF9CA3AF),
              ),
              const SizedBox(width: 4),
              Text(
                formattedDate,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: const Color(0xFF9CA3AF),
                ),
              ),
              const Spacer(),
              if (isAdminBypass)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B0764).withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Admin',
                    style: GoogleFonts.outfit(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF3B0764),
                    ),
                  ),
                )
              else
                Text(
                  '$creditsUsed créditos',
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    color: const Color(0xFF9CA3AF),
                  ),
                ),
            ],
          ),
          if (audioUrl != null && audioUrl.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.link_rounded,
                  size: 13,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    audioUrl,
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: AppTheme.primary,
                      decoration: TextDecoration.underline,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSongsError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Color(0xFFEF4444),
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              'Erro ao carregar músicas',
              style: GoogleFonts.outfit(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _songsError ?? '',
              style: GoogleFonts.outfit(
                fontSize: 13,
                color: const Color(0xFF6B7280),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _loadAllSongs,
              style: FilledButton.styleFrom(backgroundColor: AppTheme.primary),
              child: Text('Tentar novamente', style: GoogleFonts.outfit()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongsEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.music_off_rounded,
            color: Color(0xFFD1D5DB),
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            'Nenhuma música gerada ainda',
            style: GoogleFonts.outfit(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF9CA3AF),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'As músicas geradas pelos usuários aparecerão aqui.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: const Color(0xFFD1D5DB),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ─── CREDITS TAB ─────────────────────────────────────────────────────────

  Widget _buildCreditsTab() {
    final creditsState = ref.watch(creditsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Gerenciar Créditos', Icons.bolt_rounded),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(8),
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
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.bolt_rounded,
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
                            'Saldo Atual',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              color: const Color(0xFF6B7280),
                            ),
                          ),
                          Text(
                            '${creditsState.balance} créditos',
                            style: GoogleFonts.outfit(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1C1917),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _buildCreditButton(
                        label: '+500',
                        onTap: () =>
                            ref.read(creditsProvider.notifier).add(500),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildCreditButton(
                        label: '+1000',
                        onTap: () =>
                            ref.read(creditsProvider.notifier).add(1000),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildCreditButton(
                        label: '+5000',
                        onTap: () =>
                            ref.read(creditsProvider.notifier).add(5000),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader(
            'Pacotes Disponíveis',
            Icons.shopping_bag_rounded,
          ),
          const SizedBox(height: 12),
          _buildPackageInfoCard(
            credits: kPackage800Credits,
            price: kPackage800Price,
          ),
          const SizedBox(height: 10),
          _buildPackageInfoCard(
            credits: kPackage3000Credits,
            price: kPackage3000Price,
            isPopular: true,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildPackageInfoCard({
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

  // ─── HELPERS ─────────────────────────────────────────────────────────────

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.outfit(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1C1917),
          ),
        ),
      ],
    );
  }

  Widget _buildCreditButton({
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.primaryContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.primary.withAlpha(60)),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFFD97706), size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF92400E),
                ),
              ),
              Text(
                value,
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: const Color(0xFFD97706),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
