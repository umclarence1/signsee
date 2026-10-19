import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../domain/sign_recognition.dart';

enum SignCameraState {
  off,
  initializing,
  ready,
  recording,
  processing,
  result,
  error,
}

class SignCameraPanel extends StatefulWidget {
  const SignCameraPanel({
    required this.recognitionService,
    this.onSpeak,
    super.key,
  });

  final GslRecognitionService recognitionService;
  final ValueChanged<String>? onSpeak;

  @override
  State<SignCameraPanel> createState() => _SignCameraPanelState();
}

class _SignCameraPanelState extends State<SignCameraPanel> {
  CameraController? _camera;
  var _state = SignCameraState.off;
  SignRecognition? _result;
  String? _error;

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _enableCamera() async {
    setState(() {
      _state = SignCameraState.initializing;
      _error = null;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('no-camera', 'No camera was found.');
      }
      final preferred = cameras.cast<CameraDescription?>().firstWhere(
        (camera) => camera?.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      )!;
      final controller = CameraController(
        preferred,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _camera = controller;
      setState(() => _state = SignCameraState.ready);
    } on CameraException catch (error) {
      _showError(
        error.code == 'CameraAccessDenied'
            ? 'Camera permission was denied. Enable it in device settings.'
            : error.description ?? 'The camera could not be started.',
      );
    } catch (_) {
      _showError('The camera could not be started on this device.');
    }
  }

  Future<void> _startRecording() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return;
    try {
      await camera.startVideoRecording();
      if (mounted) {
        setState(() {
          _state = SignCameraState.recording;
          _result = null;
        });
      }
    } on CameraException catch (error) {
      _showError(error.description ?? 'Recording could not start.');
    }
  }

  Future<void> _stopAndRecognize() async {
    final camera = _camera;
    if (camera == null || !camera.value.isRecordingVideo) return;
    try {
      final clip = await camera.stopVideoRecording();
      if (!mounted) return;
      setState(() => _state = SignCameraState.processing);
      final result = await widget.recognitionService.recognizeVideo(clip.path);
      if (!mounted) return;
      setState(() {
        _result = result;
        _state = SignCameraState.result;
      });
    } on GslRecognitionException catch (error) {
      _showError(error.message);
    } on CameraException catch (error) {
      _showError(error.description ?? 'Recording could not be completed.');
    } catch (_) {
      _showError('The sign could not be recognized. Please try again.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _state = SignCameraState.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final cameraReady = _camera?.value.isInitialized ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ghanaian Sign Language',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Keep your face, upper body, and both hands visible. Record one sign at a time until continuous recognition is available.',
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: ColoredBox(
                      color: colors.surfaceContainerHighest,
                      child: cameraReady
                          ? CameraPreview(_camera!)
                          : _CameraPlaceholder(state: _state),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (!widget.recognitionService.isConfigured)
                  const _SetupNotice(),
                const SizedBox(height: 16),
                _CameraControls(
                  state: _state,
                  onEnable: _enableCamera,
                  onStart: _startRecording,
                  onStop: _stopAndRecognize,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SignRecognitionStatusCard(
          state: _state,
          result: _result,
          error: _error,
          onSpeak: widget.onSpeak,
          onRetry: cameraReady
              ? () => setState(() {
                  _state = SignCameraState.ready;
                  _error = null;
                })
              : _enableCamera,
        ),
      ],
    );
  }
}

class _CameraPlaceholder extends StatelessWidget {
  const _CameraPlaceholder({required this.state});

  final SignCameraState state;

  @override
  Widget build(BuildContext context) {
    if (state == SignCameraState.initializing) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Starting camera…'),
          ],
        ),
      );
    }
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.videocam_off_outlined, size: 64),
          SizedBox(height: 12),
          Text('Camera is off'),
        ],
      ),
    );
  }
}

class _SetupNotice extends StatelessWidget {
  const _SetupNotice();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cloud_off_rounded),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Camera testing is available. Recognition will activate when the GSL service URL is configured.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraControls extends StatelessWidget {
  const _CameraControls({
    required this.state,
    required this.onEnable,
    required this.onStart,
    required this.onStop,
  });

  final SignCameraState state;
  final VoidCallback onEnable;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      SignCameraState.off || SignCameraState.error => FilledButton.icon(
        onPressed: onEnable,
        icon: const Icon(Icons.videocam_rounded),
        label: const Text('Set up camera'),
      ),
      SignCameraState.initializing ||
      SignCameraState.processing => FilledButton.icon(
        onPressed: null,
        icon: SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        label: Text('Please wait'),
      ),
      SignCameraState.recording => FilledButton.icon(
        onPressed: onStop,
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.error,
          foregroundColor: Theme.of(context).colorScheme.onError,
        ),
        icon: const Icon(Icons.stop_rounded),
        label: const Text('Stop and recognize'),
      ),
      SignCameraState.ready || SignCameraState.result => FilledButton.icon(
        onPressed: onStart,
        icon: const Icon(Icons.fiber_manual_record_rounded),
        label: const Text('Start signing'),
      ),
    };
  }
}

class SignRecognitionStatusCard extends StatelessWidget {
  const SignRecognitionStatusCard({
    required this.state,
    required this.onRetry,
    this.result,
    this.error,
    this.onSpeak,
    super.key,
  });

  final ValueChanged<String>? onSpeak;
  final SignCameraState state;
  final SignRecognition? result;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (state == SignCameraState.processing) {
      return const Card(
        child: ListTile(
          leading: CircularProgressIndicator(),
          title: Text('Recognizing your sign…'),
          subtitle: Text('Keep this screen open.'),
        ),
      );
    }
    if (state == SignCameraState.error && error != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Recognition unavailable',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(error!),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    if (state == SignCameraState.result && result != null) {
      final percentage = (result!.confidence * 100).round();
      final lowConfidence = result!.confidence < 0.65;
      return Semantics(
        liveRegion: true,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Recognized sign',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                SelectableText(
                  result!.text,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text('Confidence: $percentage%'),
                if (lowConfidence) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Low confidence—please confirm the result or record the sign again.',
                  ),
                ],
                if (onSpeak != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const Key('speak-sign-result'),
                    onPressed: () => onSpeak!(result!.text),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const Text('Speak this sign'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return const Card(
      child: ListTile(
        leading: Icon(Icons.sign_language_rounded),
        title: Text('Recognition result'),
        subtitle: Text('Your recognized sign will appear here.'),
      ),
    );
  }
}
