import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:eco_echo/data/audio/audio_player_service.dart';
import 'package:eco_echo/data/focus/dnd_focus_service.dart';
import 'package:eco_echo/data/repositories/mix_repository_impl.dart';
import 'package:eco_echo/data/repositories/sound_repository_impl.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';
import 'package:eco_echo/domain/services/audio_service.dart';
import 'package:eco_echo/domain/services/focus_service.dart';
import 'package:eco_echo/presentation/screens/dashboard_screen.dart';
import 'package:eco_echo/presentation/viewmodels/dashboard_view_model.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EcoEchoApp());
}

class EcoEchoApp extends StatelessWidget {
  const EcoEchoApp({
    super.key,
    this.repositoryOverride,
    this.soundRepositoryOverride,
    this.audioServiceOverride,
    this.focusServiceOverride,
  });

  /// Allows tests to inject fakes instead of the real SQLite/audio backends.
  final MixRepository? repositoryOverride;
  final SoundRepository? soundRepositoryOverride;
  final AudioService? audioServiceOverride;
  final FocusService? focusServiceOverride;

  // Single seed colour drives both the light and dark Material 3 schemes.
  static const Color _seed = Color(0xFF2E7D5B); // eco green

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Repository contracts -> SQLite-backed implementations.
        Provider<MixRepository>(
          create: (_) => repositoryOverride ?? MixRepositoryImpl(),
        ),
        Provider<SoundRepository>(
          create: (_) => soundRepositoryOverride ?? SoundRepositoryImpl(),
        ),
        // Audio contract -> audioplayers-backed implementation. Disposed with
        // the app so native players are released.
        Provider<AudioService>(
          create: (_) => audioServiceOverride ?? AudioPlayerService(),
          dispose: (_, service) => service.dispose(),
        ),
        // Focus contract -> Android-DND-backed implementation. Silences
        // notifications while Deep Focus is on.
        Provider<FocusService>(
          create: (_) => focusServiceOverride ?? DndFocusService(),
        ),
        // Dashboard ViewModel lives for the app's lifetime (owns the sensor
        // subscription). The Mixer ViewModel is scoped per-route instead.
        ChangeNotifierProvider<DashboardViewModel>(
          create: (context) => DashboardViewModel(
            context.read<MixRepository>(),
            context.read<SoundRepository>(),
            context.read<AudioService>(),
            context.read<FocusService>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'EcoEcho',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: _seed),
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: _seed,
            brightness: Brightness.dark,
          ),
        ),
        themeMode: ThemeMode.system, // tracks Light/Dark from the OS
        home: const DashboardScreen(),
      ),
    );
  }
}
