import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'dart:typed_data';

import '../presentation/audio_player_screen/audio_player_screen.dart';
import '../presentation/generated_lyrics_screen/generated_lyrics_screen.dart';
import '../presentation/home_screen/home_screen.dart';
import '../presentation/my_stories_screen/my_stories_screen.dart';
import '../presentation/sign_up_login_screen/sign_up_login_screen.dart';
import '../presentation/story_submission_screen/story_submission_screen.dart';
import '../presentation/professional_area_screen/professional_area_screen.dart';
import '../widgets/app_scaffold.dart';
import '../presentation/settings_screen/settings_screen.dart';
import '../presentation/admin_panel_screen/admin_panel_screen.dart';
import '../presentation/video_preview_screen/video_preview_screen.dart';
import '../presentation/voice_avatar_recording_screen/voice_avatar_recording_screen.dart';
import '../presentation/payment_receipt_screen/payment_receipt_screen.dart';
import '../presentation/midia_marketing_screen/midia_marketing_screen.dart';
import '../presentation/filme_historia_screen/filme_historia_screen.dart';
import '../presentation/payment_success_screen/payment_success_screen.dart';
import '../presentation/artist_upload_screen/artist_upload_screen.dart';
import '../presentation/ventura_chat_screen/ventura_chat_screen.dart';
import '../presentation/streaming_catalog_screen/streaming_catalog_screen.dart';

class AppRoutes {
  static const String initial = '/';
  static const String homeScreen = '/home-screen';
  static const String signUpLoginScreen = '/sign-up-login-screen';
  static const String storySubmissionScreen = '/story-submission-screen';
  static const String generatedLyricsScreen = '/generated-lyrics-screen';
  static const String audioPlayerScreen = '/audio-player-screen';
  static const String myStoriesScreen = '/my-stories-screen';
  static const String settingsScreen = '/settings-screen';
  static const String adminPanelScreen = '/admin-panel-screen';
  static const String videoPreviewScreen = '/video-preview-screen';
  static const String voiceAvatarRecordingScreen =
      '/voice-avatar-recording-screen';
  static const String paymentReceiptScreen = '/payment-receipt-screen';
  static const String professionalAreaScreen = '/professional-area-screen';
  static const String midiaMarketingScreen = '/midia-marketing-screen';
  static const String filmeHistoriaScreen = '/filme-historia-screen';
  static const String paymentSuccessScreen = '/sucesso';
  static const String artistUploadScreen = '/artist-upload-screen';
  static const String venturaChatScreen = '/ventura-chat-screen';
  static const String streamingCatalogScreen = '/streaming-catalog-screen';
}

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.initial,
  routes: [
    GoRoute(
      path: AppRoutes.streamingCatalogScreen,
      builder: (context, state) => const StreamingCatalogScreen(),
    ),
    GoRoute(
      path: AppRoutes.venturaChatScreen,
      builder: (context, state) => const VenturaChatScreen(),
    ),
    GoRoute(
      path: AppRoutes.artistUploadScreen,
      builder: (context, state) => const ArtistUploadScreen(),
    ),
    GoRoute(
      path: AppRoutes.paymentSuccessScreen,
      builder: (context, state) => PaymentSuccessScreen(
        sessionId: state.uri.queryParameters['session_id'],
      ),
    ),
    GoRoute(
      path: AppRoutes.initial,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const SignUpLoginScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.signUpLoginScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const SignUpLoginScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
            child: child,
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.storySubmissionScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const StorySubmissionScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.filmeHistoriaScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const FilmeHistoriaScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.generatedLyricsScreen,
      pageBuilder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return CustomTransitionPage(
          key: state.pageKey,
          child: GeneratedLyricsScreen(
            storyText: extra?['storyText'] as String?,
            songTitle: extra?['songTitle'] as String?,
            musicStyle: extra?['musicStyle'] as String?,
            generatedLyrics: extra?['generatedLyrics'] as String?,
            visualScenario: extra?['visualScenario'] as String?,
          ),
          transitionDuration: const Duration(milliseconds: 280),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position:
                  Tween<Offset>(
                    begin: const Offset(0.04, 0),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
              child: FadeTransition(opacity: animation, child: child),
            );
          },
        );
      },
    ),
    GoRoute(
      path: AppRoutes.audioPlayerScreen,
      pageBuilder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return CustomTransitionPage(
          key: state.pageKey,
          child: AudioPlayerScreen(
            audioUrl: extra?['audioUrl'] as String?,
            songTitle: extra?['songTitle'] as String?,
            musicStyle: extra?['musicStyle'] as String?,
            imageUrl: extra?['imageUrl'] as String?,
            duration: extra?['duration'] as double?,
            audioBytes: extra?['audioBytes'] as Uint8List?,
          ),
          transitionDuration: const Duration(milliseconds: 350),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ),
              child: child,
            );
          },
        );
      },
    ),
    GoRoute(
      path: AppRoutes.videoPreviewScreen,
      pageBuilder: (context, state) {
        final extra = state.extra as Map<String, dynamic>?;
        return CustomTransitionPage(
          key: state.pageKey,
          child: VideoPreviewScreen(
            videoUrl: extra?['videoUrl'] as String?,
            songTitle: extra?['songTitle'] as String?,
            musicStyle: extra?['musicStyle'] as String?,
            thumbnailUrl: extra?['thumbnailUrl'] as String?,
          ),
          transitionDuration: const Duration(milliseconds: 350),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ),
              child: child,
            );
          },
        );
      },
    ),
    GoRoute(
      path: AppRoutes.voiceAvatarRecordingScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const VoiceAvatarRecordingScreen(),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.settingsScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const SettingsScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.adminPanelScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const AdminPanelScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.paymentReceiptScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const PaymentReceiptScreen(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0.04, 0),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.professionalAreaScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const ProfessionalAreaScreen(),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.midiaMarketingScreen,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const MidiaMarketingScreen(),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: FadeTransition(opacity: animation, child: child),
          );
        },
      ),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppScaffold(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.homeScreen,
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.myStoriesScreen,
              builder: (context, state) => const MyStoriesScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
