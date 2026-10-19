import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../domain/gsl_sign.dart';

class GslDictionaryPanel extends StatefulWidget {
  const GslDictionaryPanel({this.initialQuery = '', super.key});

  final String initialQuery;

  @override
  State<GslDictionaryPanel> createState() => _GslDictionaryPanelState();
}

class _GslDictionaryPanelState extends State<GslDictionaryPanel> {
  late final TextEditingController _search;
  GslSign? _selected;
  List<GslSign> _playlist = const [];
  var _playlistIndex = 0;
  VideoPlayerController? _video;
  String? _videoError;
  bool _advancing = false;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.initialQuery);
    if (widget.initialQuery.trim().isNotEmpty) {
      _playPhrase();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _select(GslSign sign, {int? playlistIndex}) async {
    final previous = _video;
    final controller = VideoPlayerController.asset(sign.assetPath);
    setState(() {
      _selected = sign;
      if (playlistIndex != null) _playlistIndex = playlistIndex;
      _video = controller;
      _videoError = null;
    });
    await previous?.dispose();
    try {
      await controller.initialize();
      await controller.setLooping(false);
      controller.addListener(_handleVideoProgress);
      await controller.play();
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      if (mounted) {
        setState(() => _videoError = 'This sign video could not be opened.');
      }
    }
  }

  void _playPhrase() {
    final match = matchStarterGsl(_search.text);
    setState(() {
      _playlist = match.signs;
      _playlistIndex = 0;
    });
    if (_playlist.isNotEmpty) {
      _select(_playlist.first, playlistIndex: 0);
    }
  }

  void _handleVideoProgress() {
    final controller = _video;
    if (controller == null || !controller.value.isInitialized || _advancing) {
      return;
    }
    final finished = controller.value.duration > Duration.zero &&
        controller.value.position >= controller.value.duration;
    if (finished && _playlistIndex < _playlist.length - 1) {
      _advancing = true;
      final next = _playlistIndex + 1;
      _select(_playlist[next], playlistIndex: next).whenComplete(() {
        _advancing = false;
      });
    }
  }

  void _moveInPlaylist(int offset) {
    final next = _playlistIndex + offset;
    if (next >= 0 && next < _playlist.length) {
      _select(_playlist[next], playlistIndex: next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final filtered = starterGslSigns
        .where((sign) => sign.displayName.toLowerCase().contains(query))
        .toList();
    final match = matchStarterGsl(_search.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('gsl-search-field'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Search or enter English words',
            hintText: 'For example: doctor, water, please',
            prefixIcon: Icon(Icons.search_rounded),
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          key: const Key('play-gsl-phrase'),
          onPressed: match.signs.isEmpty ? null : _playPhrase,
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: Text(
            match.signs.length == 1
                ? 'Play 1 available sign'
                : 'Play ${match.signs.length} available signs',
          ),
        ),
        if (query.isNotEmpty && match.unsupportedWords.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Not available yet: ${match.unsupportedWords.join(', ')}',
            key: const Key('gsl-unsupported-words'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        if (_selected != null) _buildPlayer(context),
        if (_selected != null) const SizedBox(height: 16),
        Text(
          'Starter dictionary (${starterGslSigns.length} signs)',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          const Card(
            child: ListTile(
              title: Text('No matching sign'),
              subtitle: Text(
                'Unsupported words are shown above instead of being skipped.',
              ),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sign in filtered)
                ActionChip(
                  avatar: const Icon(Icons.sign_language_rounded),
                  label: Text(sign.displayName),
                  onPressed: () => _select(sign),
                ),
            ],
          ),
        const SizedBox(height: 16),
        const Text(
          'Experimental dataset preview. Human review and commercial-use permission are required before release.',
        ),
      ],
    );
  }

  Widget _buildPlayer(BuildContext context) {
    final controller = _video;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _selected!.displayName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (_playlist.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Sign ${_playlistIndex + 1} of ${_playlist.length}',
                key: const Key('gsl-playlist-progress'),
              ),
            ],
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: controller?.value.isInitialized == true
                  ? controller!.value.aspectRatio
                  : 16 / 9,
              child: ColoredBox(
                color: Colors.black,
                child: _videoError != null
                    ? Center(
                        child: Text(
                          _videoError!,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    : controller?.value.isInitialized == true
                    ? VideoPlayer(controller!)
                    : const Center(child: CircularProgressIndicator()),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: controller?.value.isInitialized == true
                      ? () async {
                          controller!.value.isPlaying
                              ? await controller.pause()
                              : await controller.play();
                          if (mounted) setState(() {});
                        }
                      : null,
                  icon: Icon(
                    controller?.value.isPlaying == true
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    controller?.value.isPlaying == true ? 'Pause' : 'Play',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: controller?.value.isInitialized == true
                      ? () => controller!.seekTo(Duration.zero)
                      : null,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Replay'),
                ),
                OutlinedButton.icon(
                  onPressed: controller?.value.isInitialized == true
                      ? () => controller!.setPlaybackSpeed(0.5)
                      : null,
                  icon: const Icon(Icons.slow_motion_video_rounded),
                  label: const Text('Slow'),
                ),
                OutlinedButton.icon(
                  onPressed: _playlistIndex > 0
                      ? () => _moveInPlaylist(-1)
                      : null,
                  icon: const Icon(Icons.skip_previous_rounded),
                  label: const Text('Previous'),
                ),
                OutlinedButton.icon(
                  onPressed: _playlistIndex < _playlist.length - 1
                      ? () => _moveInPlaylist(1)
                      : null,
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
