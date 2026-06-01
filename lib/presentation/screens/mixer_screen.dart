import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:eco_echo/data/models/sound_model.dart';
import 'package:eco_echo/presentation/sound_icons.dart';
import 'package:eco_echo/presentation/viewmodels/mixer_view_model.dart';

/// UI Layer — Mixer screen.
///
/// A name field, a live audio-preview toggle, and the sound catalog: tap a
/// sound to include it in the mix, then adjust its volume. Any combination —
/// or a single sound — is a valid mix. The app-bar menu lets the user add new
/// sounds to the catalog or delete their own. Save persists the mix and pops.
class MixerScreen extends StatefulWidget {
  const MixerScreen({super.key});

  @override
  State<MixerScreen> createState() => _MixerScreenState();
}

class _MixerScreenState extends State<MixerScreen> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    final vm = context.read<MixerViewModel>();
    _nameController = TextEditingController(text: vm.name);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final vm = context.read<MixerViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final success = await vm.saveMix();
    if (!mounted) return;

    if (success) {
      navigator.pop();
    } else {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Name your soundscape and pick at least one sound.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MixerViewModel>();

    return Scaffold(
      appBar: AppBar(
        title: Text(vm.isEditing ? 'Edit Soundscape' : 'New Soundscape'),
        actions: [
          IconButton(
            tooltip: 'Add a sound',
            icon: const Icon(Icons.library_add_outlined),
            onPressed: () => _showAddSoundSheet(context, vm),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Mix name',
              hintText: 'e.g. Rainy Study Session',
              prefixIcon: Icon(Icons.edit_outlined),
              border: OutlineInputBorder(),
            ),
            onChanged: vm.setName,
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: vm.togglePreview,
            icon: Icon(vm.isPreviewing ? Icons.pause : Icons.play_arrow),
            label: Text(vm.isPreviewing ? 'Pause preview' : 'Preview mix'),
          ),
          const SizedBox(height: 16),
          Text('Sounds', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final sound in vm.catalog) _SoundTile(sound: sound),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: vm.canSave ? _save : null,
            icon: vm.isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: const Text('Save Soundscape'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddSoundSheet(
      BuildContext context, MixerViewModel vm) async {
    final result = await showModalBottomSheet<Sound>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddSoundSheet(),
    );
    if (result != null) await vm.addSound(result);
  }
}

/// One catalog row: an include toggle, the sound's name/icon, a volume slider
/// (shown only when selected), and a delete action for user-added sounds.
class _SoundTile extends StatelessWidget {
  const _SoundTile({required this.sound});

  final Sound sound;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MixerViewModel>();
    final selected = vm.isSelected(sound);
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      color: selected
          ? colorScheme.secondaryContainer
          : colorScheme.surfaceContainerHighest,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          children: [
            Row(
              children: [
                Icon(soundIcon(sound.iconName)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    sound.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (selected)
                  Text(
                    '${(vm.volumeOf(sound) * 100).round()}%',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                if (!sound.isBuiltIn)
                  IconButton(
                    tooltip: 'Delete sound',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => vm.deleteSound(sound),
                  ),
                Switch(
                  value: selected,
                  onChanged: (_) => vm.toggleSound(sound),
                ),
              ],
            ),
            if (selected)
              Slider(
                value: vm.volumeOf(sound),
                divisions: 20,
                label: '${(vm.volumeOf(sound) * 100).round()}%',
                onChanged: (v) => vm.setVolume(sound, v),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet for adding a user sound. The user picks an mp3/wav file from
/// device storage, names it, and chooses an icon. The picked file stays where
/// it is on disk; its absolute path is stored so the audio layer can play it
/// directly as a device file.
class _AddSoundSheet extends StatefulWidget {
  const _AddSoundSheet();

  @override
  State<_AddSoundSheet> createState() => _AddSoundSheetState();
}

class _AddSoundSheetState extends State<_AddSoundSheet> {
  final _nameController = TextEditingController();
  String _iconName = selectableSoundIcons.keys.first;

  /// Absolute path of the file the user picked, or null until they pick one.
  String? _filePath;

  /// The picked file's display name, shown in the UI.
  String? _fileName;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _canAdd =>
      _nameController.text.trim().isNotEmpty && _filePath != null;

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['mp3', 'wav'],
    );
    final picked = result?.files.single;
    final path = picked?.path;
    if (path == null) return; // cancelled, or no path (e.g. web)
    setState(() {
      _filePath = path;
      _fileName = picked!.name;
      // Pre-fill the name from the filename (minus extension) if left blank.
      if (_nameController.text.trim().isEmpty) {
        final dot = picked.name.lastIndexOf('.');
        _nameController.text =
            dot > 0 ? picked.name.substring(0, dot) : picked.name;
      }
    });
  }

  void _submit() {
    if (!_canAdd) return;
    Navigator.of(context).pop(
      Sound(
        name: _nameController.text.trim(),
        assetPath: _filePath!,
        iconName: _iconName,
        isLocalFile: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add a sound', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _pickFile,
            icon: const Icon(Icons.audio_file_outlined),
            label: Text(_fileName ?? 'Choose file (mp3/wav)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. Campfire',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in selectableSoundIcons.entries)
                ChoiceChip(
                  avatar: Icon(entry.value, size: 18),
                  label: const Text(''),
                  selected: _iconName == entry.key,
                  onSelected: (_) => setState(() => _iconName = entry.key),
                ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _canAdd ? _submit : null,
            child: const Text('Add sound'),
          ),
        ],
      ),
    );
  }
}
