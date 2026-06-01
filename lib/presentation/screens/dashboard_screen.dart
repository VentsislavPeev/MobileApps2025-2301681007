import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:eco_echo/data/models/sound_mix_model.dart';
import 'package:eco_echo/domain/repositories/mix_repository.dart';
import 'package:eco_echo/domain/repositories/sound_repository.dart';
import 'package:eco_echo/domain/services/audio_service.dart';
import 'package:eco_echo/presentation/screens/mixer_screen.dart';
import 'package:eco_echo/presentation/viewmodels/dashboard_view_model.dart';
import 'package:eco_echo/presentation/viewmodels/mixer_view_model.dart';

/// UI Layer — Dashboard screen.
///
/// Shows tap-to-play presets, the list of saved mixes (swipe- or button-delete,
/// tap to play), a Deep Focus control (latching button + soundscape picker),
/// and a FAB to open the Mixer. When Deep Focus is active the screen dims to a
/// calmer palette and the chosen focus soundscape plays.
/// Opens the Mixer with a fresh, route-scoped [MixerViewModel]. If [initial] is
/// given (e.g. a preset to customize) its values are pre-loaded. Top-level so
/// both the FAB and the preset chips can call it.
Future<void> _openMixer(BuildContext context, {SoundMix? initial}) async {
  final mixRepository = context.read<MixRepository>();
  final soundRepository = context.read<SoundRepository>();
  final audio = context.read<AudioService>();
  final dashboard = context.read<DashboardViewModel>();
  final navigator = Navigator.of(context);

  // Hand audio over cleanly: stop dashboard playback before previewing.
  await dashboard.stopPlayback();

  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider(
        create: (_) {
          final vm = MixerViewModel(
            mixRepository,
            soundRepository,
            audio,
            catalog: dashboard.sounds,
          );
          if (initial != null) vm.loadMix(initial);
          return vm;
        },
        child: const MixerScreen(),
      ),
    ),
  );

  // Refresh after returning from the Mixer (sounds may have changed too).
  await dashboard.load();
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Only rebuild the shell when these flags flip.
    final isDeepFocus =
        context.select<DashboardViewModel, bool>((vm) => vm.isDeepFocusMode);
    final hasPlayback =
        context.select<DashboardViewModel, bool>((vm) => vm.hasPlayback);
    final colorScheme = Theme.of(context).colorScheme;
    final background =
        isDeepFocus ? colorScheme.surfaceContainerHighest : colorScheme.surface;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      color: background,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('EcoEcho'),
          backgroundColor:
              isDeepFocus ? colorScheme.surfaceContainerHighest : null,
          actions: [
            if (hasPlayback)
              IconButton(
                tooltip: 'Stop playback',
                icon: const Icon(Icons.stop_circle_outlined),
                onPressed: () =>
                    context.read<DashboardViewModel>().stopPlayback(),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _DeepFocusCard(),
              const _PresetsRow(),
              const Expanded(child: _MixList()),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openMixer(context),
          icon: const Icon(Icons.add),
          label: const Text('New Mix'),
        ),
      ),
    );
  }
}

/// Deep Focus control: a soundscape picker plus a state indicator. The button
/// in the app bar does the toggling; this card chooses *what* plays.
class _DeepFocusCard extends StatelessWidget {
  const _DeepFocusCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Consumer<DashboardViewModel>(
      builder: (context, vm, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Card(
            elevation: 0,
            color: vm.isDeepFocusMode
                ? colorScheme.tertiaryContainer
                : colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        vm.isDeepFocusMode
                            ? Icons.self_improvement
                            : Icons.nightlight_outlined,
                        color: colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        vm.isDeepFocusMode
                            ? 'Deep Focus Mode — on'
                            : 'Deep Focus Mode',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Soundscape for Deep Focus',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  _FocusMixDropdown(vm: vm),
                  const SizedBox(height: 4),
                  Text(
                    vm.isDeepFocusMode
                        ? 'Turn the phone face up to exit.'
                        : 'Place the phone face down to begin.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const _NotificationAccessNote(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A small status line under the Deep Focus card about silencing notifications.
///
/// On Android it shows whether notifications will be muted in Deep Focus, with
/// a "Grant access" action when the user hasn't given Do Not Disturb access yet.
/// On platforms that can't silence notifications (iOS/desktop) it shows nothing.
class _NotificationAccessNote extends StatefulWidget {
  const _NotificationAccessNote();

  @override
  State<_NotificationAccessNote> createState() =>
      _NotificationAccessNoteState();
}

/// The three states the note can be in: hidden (unsupported platform),
/// granted (will silence), or supported-but-needs-access.
enum _NoteState { hidden, granted, needsAccess }

class _NotificationAccessNoteState extends State<_NotificationAccessNote> {
  late Future<_NoteState> _state;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    final vm = context.read<DashboardViewModel>();
    _state = () async {
      if (!await vm.supportsNotificationSilencing) return _NoteState.hidden;
      return await vm.canSilenceNotifications
          ? _NoteState.granted
          : _NoteState.needsAccess;
    }();
  }

  Future<void> _grant() async {
    await context.read<DashboardViewModel>().requestNotificationAccess();
    // Re-check after the user returns from the settings screen.
    if (mounted) setState(_refresh);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return FutureBuilder<_NoteState>(
      future: _state,
      builder: (context, snapshot) {
        final state = snapshot.data ?? _NoteState.hidden;

        switch (state) {
          case _NoteState.hidden:
            return const SizedBox.shrink();
          case _NoteState.granted:
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Notifications are silenced in Deep Focus.',
                style: textTheme.bodySmall,
              ),
            );
          case _NoteState.needsAccess:
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Allow Do Not Disturb access to silence notifications.',
                      style: textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _grant,
                    child: const Text('Grant access'),
                  ),
                ],
              ),
            );
        }
      },
    );
  }
}

class _FocusMixDropdown extends StatelessWidget {
  const _FocusMixDropdown({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final choices = vm.focusChoices;
    if (choices.isEmpty) {
      return Text(
        'No soundscapes available yet.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }

    // Match the current selection by identity/id against the choices list so
    // the dropdown value is one of its items.
    SoundMix? value;
    for (final c in choices) {
      if (identical(c, vm.focusMix) ||
          (c.id != null && c.id == vm.focusMix?.id)) {
        value = c;
        break;
      }
    }

    return DropdownButton<SoundMix>(
      isExpanded: true,
      value: value,
      items: [
        for (final mix in choices)
          DropdownMenuItem(value: mix, child: Text(mix.name)),
      ],
      onChanged: (mix) => vm.setFocusMix(mix),
    );
  }
}

/// Horizontal strip of built-in presets. Tap to play/stop; long-press to open
/// the preset in the Mixer for customizing.
class _PresetsRow extends StatelessWidget {
  const _PresetsRow();

  @override
  Widget build(BuildContext context) {
    final presets =
        context.select<DashboardViewModel, List<SoundMix>>((vm) => vm.presets);

    if (presets.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text('Presets', style: Theme.of(context).textTheme.titleSmall),
        ),
        SizedBox(
          height: 56,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: presets.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) => _PresetChip(preset: presets[index]),
          ),
        ),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({required this.preset});

  final SoundMix preset;

  @override
  Widget build(BuildContext context) {
    final isPlaying =
        context.select<DashboardViewModel, bool>((vm) => vm.isPlaying(preset));

    return GestureDetector(
      onLongPress: () => _openForCustomize(context),
      child: ActionChip(
        avatar: Icon(isPlaying ? Icons.stop : Icons.play_arrow, size: 18),
        label: Text(preset.name),
        onPressed: () =>
            context.read<DashboardViewModel>().togglePlayback(preset),
        tooltip: 'Long-press to customize',
      ),
    );
  }

  void _openForCustomize(BuildContext context) {
    _openMixer(context, initial: preset);
  }
}

/// The list of saved mixes. Uses `select` so it only rebuilds when the mixes
/// list actually changes.
class _MixList extends StatelessWidget {
  const _MixList();

  @override
  Widget build(BuildContext context) {
    final isLoading =
        context.select<DashboardViewModel, bool>((vm) => vm.isLoading);
    final mixes =
        context.select<DashboardViewModel, List<SoundMix>>((vm) => vm.mixes);

    if (isLoading && mixes.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (mixes.isEmpty) {
      return const _EmptyState();
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: mixes.length,
      itemBuilder: (context, index) => _MixCard(mix: mixes[index]),
    );
  }
}

class _MixCard extends StatelessWidget {
  const _MixCard({required this.mix});

  final SoundMix mix;

  void _delete(BuildContext context) {
    final id = mix.id;
    if (id != null) {
      context.read<DashboardViewModel>().deleteMix(id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Deleted "${mix.name}"')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isPlaying =
        context.select<DashboardViewModel, bool>((vm) => vm.isPlaying(mix));
    // Resolve sound names for the subtitle from the catalog.
    final sounds = context.read<DashboardViewModel>().sounds;
    final nameById = {
      for (final s in sounds)
        if (s.id != null) s.id!: s.name,
    };
    final summary = mix.levels.entries
        .map((e) => nameById[e.key])
        .whereType<String>()
        .join('  ·  ');

    return Dismissible(
      key: ValueKey(mix.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(context),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.delete, color: colorScheme.onErrorContainer),
      ),
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(
          onTap: () => context.read<DashboardViewModel>().togglePlayback(mix),
          leading: IconButton(
            tooltip: isPlaying ? 'Stop' : 'Play',
            icon: Icon(
              isPlaying ? Icons.stop_circle : Icons.play_circle_fill,
              size: 40,
              color: colorScheme.primary,
            ),
            onPressed: () =>
                context.read<DashboardViewModel>().togglePlayback(mix),
          ),
          title: Text(mix.name),
          subtitle: Text(summary.isEmpty ? 'No sounds' : summary),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Delete',
            onPressed: () => _delete(context),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.library_music_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            'No saved soundscapes yet',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Play a preset above, or tap "New Mix" to create your own.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
