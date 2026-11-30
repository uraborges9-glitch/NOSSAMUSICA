import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/plan_notifier.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_icon_widget.dart';
import '../../widgets/custom_image_widget.dart';
import './widgets/hero_carousel_widget.dart';
import './widgets/mood_mix_strip_widget.dart';
import './widgets/recent_strip_widget.dart';
import './widgets/trending_strip_widget.dart';
import './widgets/realtime_music_sync_widget.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // TODO: Replace with [Riverpod/Bloc] for production

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTablet = MediaQuery.of(context).size.width >= 600;

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Gradient AppBar
            SliverAppBar(
              pinned: true,
              expandedHeight: 0,
              backgroundColor: AppTheme.primary,
              flexibleSpace: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.primary, Color(0xFF9F67F5)],
                  ),
                ),
              ),
              title: Text(
                'Nossa Música',
                style: GoogleFonts.outfit(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              actions: [
                IconButton(
                  onPressed: () {},
                  icon: const CustomIconWidget(
                    iconName: 'notifications_outlined',
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                IconButton(
                  onPressed: () => context.push('/settings-screen'),
                  icon: const CustomIconWidget(
                    iconName: 'settings_outlined',
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: GestureDetector(
                    onTap: () {},
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: ClipOval(
                        child: CustomImageWidget(
                          imageUrl:
                              'https://images.pexels.com/photos/1239291/pexels-photo-1239291.jpeg?auto=compress&cs=tinysrgb&w=100',
                          width: 34,
                          height: 34,
                          fit: BoxFit.cover,
                          semanticLabel:
                              'Foto de perfil da usuária, mulher jovem brasileira sorrindo',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  // Hero Carousel
                  const HeroCarouselWidget(),

                  const SizedBox(height: 24),

                  // Trending Section
                  _buildSectionHeader(context, 'Em Alta Agora', 'Ver Tudo'),
                  const SizedBox(height: 12),
                  const TrendingStripWidget(),

                  const SizedBox(height: 24),

                  // Mood Mixes
                  _buildSectionHeader(context, 'Misturas de Humor', 'Ver Tudo'),
                  const SizedBox(height: 12),
                  const MoodMixStripWidget(),

                  const SizedBox(height: 24),

                  // Create CTA Banner — Pilar A: Modo História
                  _buildCreateBanner(context),

                  const SizedBox(height: 16),

                  // Pilar B: Área do Profissional
                  _buildProfessionalBanner(context),

                  const SizedBox(height: 16),

                  // Voice & Avatar Recording Banner
                  _buildRecordingBanner(context),

                  const SizedBox(height: 16),

                  // Streaming Nossa Música (catálogo + Gerar Clipe 40s)
                  _buildStreamingCatalogButton(context),
                  const SizedBox(height: 12),

                  // Chat da Ventura IA (oferta Magazine Ventura)
                  _buildVenturaChatButton(context),

                  // Botão exclusivo da artista (somente uraborges9@gmail.com)
                  if (isArtistEmail(
                    Supabase.instance.client.auth.currentUser?.email,
                  )) ...[
                    const SizedBox(height: 16),
                    _buildArtistPanelButton(context),
                  ],

                  const SizedBox(height: 24),

                  // Real-time Music Sync
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(
                          'Músicas em Tempo Real',
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1C1917),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const RealtimeMusicSyncWidget(),

                  const SizedBox(height: 24),

                  // Recently Played
                  _buildSectionHeader(
                    context,
                    'Tocados Recentemente',
                    'Ver Tudo',
                  ),
                  const SizedBox(height: 12),
                  const RecentStripWidget(),

                  // Bottom padding for floating nav
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/story-submission-screen'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const CustomIconWidget(
          iconName: 'auto_awesome',
          color: Colors.white,
          size: 20,
        ),
        label: Text(
          'Criar Música',
          style: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title,
    String action,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.outfit(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1C1917),
            ),
          ),
          GestureDetector(
            onTap: () {},
            child: Text(
              action,
              style: GoogleFonts.outfit(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF7C3AED), Color(0xFFA855F7)],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withAlpha(77),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(30),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'PILAR A — MODO HISTÓRIA',
                      style: GoogleFonts.outfit(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sua história merece\numa música única ✨',
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Letra (OpenAI/Gemini) + Servidor GPU',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.white.withAlpha(180),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => context.push('/story-submission-screen'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        'Criar Agora',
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
            ),
            const SizedBox(width: 16),
            const CustomIconWidget(
              iconName: 'music_note',
              color: Colors.white,
              size: 56,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfessionalBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GestureDetector(
        onTap: () => context.push('/professional-area-screen'),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF00D4FF).withAlpha(80)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF00D4FF).withAlpha(40),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00D4FF).withAlpha(40),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFF00D4FF).withAlpha(100),
                        ),
                      ),
                      child: Text(
                        'PILAR B — ÁREA DO PROFISSIONAL',
                        style: GoogleFonts.outfit(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF00D4FF),
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Já tem o áudio pronto?\nEnvie e gere o lip-sync 🎬',
                      style: GoogleFonts.outfit(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Upload MP3/WAV • Servidor GPU',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: Colors.white.withAlpha(160),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00D4FF).withAlpha(40),
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(
                          color: const Color(0xFF00D4FF).withAlpha(120),
                        ),
                      ),
                      child: Text(
                        'Acessar Área Pro',
                        style: GoogleFonts.outfit(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF00D4FF),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFF00D4FF).withAlpha(30),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF00D4FF).withAlpha(80),
                  ),
                ),
                child: const Icon(
                  Icons.upload_file_rounded,
                  color: Color(0xFF00D4FF),
                  size: 28,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecordingBanner(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GestureDetector(
        onTap: () => context.push('/voice-avatar-recording-screen'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0F172A), Color(0xFF1E1B4B)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.primary.withAlpha(80)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primary.withAlpha(40),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primary, Color(0xFF9F67F5)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Grave seu Avatar & Voz 🎤',
                      style: GoogleFonts.outfit(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'A IA captura seu rosto e timbre vocal para criar seu personagem',
                      style: GoogleFonts.outfit(
                        fontSize: 11,
                        color: Colors.white.withAlpha(180),
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withAlpha(40),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStreamingCatalogButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => context.push('/streaming-catalog-screen'),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.library_music_outlined),
          label: Text(
            'Streaming Nossa Música',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _buildVenturaChatButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () => context.push('/ventura-chat-screen'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.primary,
            side: const BorderSide(color: AppTheme.primary, width: 1.5),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.auto_awesome),
          label: Text(
            'Conversar com a Ventura IA',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _buildArtistPanelButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => context.push('/artist-upload-screen'),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.cloud_upload_outlined),
          label: Text(
            'Painel de upload da artista',
            style: GoogleFonts.outfit(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
