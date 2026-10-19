import 'package:flutter/material.dart';

class SpeechComposer extends StatefulWidget {
  const SpeechComposer({
    required this.onSend,
    required this.onListen,
    required this.onSpeak,
    required this.onShowInGsl,
    required this.isRecording,
    required this.isProcessing,
    super.key,
  });

  final ValueChanged<String> onSend;
  final VoidCallback onListen;
  final ValueChanged<String> onSpeak;
  final ValueChanged<String> onShowInGsl;
  final bool isRecording;
  final bool isProcessing;

  @override
  State<SpeechComposer> createState() => _SpeechComposerState();
}

class _SpeechComposerState extends State<SpeechComposer> {
  final _controller = TextEditingController();
  var _hasText = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _controller.clear();
    setState(() => _hasText = false);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Say or type a message',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Choose the input and output languages, then type a message to translate and speak it.',
            ),
            const SizedBox(height: 20),
            TextField(
              key: const Key('communication-message-field'),
              controller: _controller,
              minLines: 3,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              onChanged: (value) {
                final hasText = value.trim().isNotEmpty;
                if (hasText != _hasText) setState(() => _hasText = hasText);
              },
              decoration: const InputDecoration(
                labelText: 'Message',
                hintText: 'Type what you want to say',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  key: const Key('send-message-button'),
                  onPressed: _hasText && !widget.isProcessing ? _send : null,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Add message'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.isProcessing ? null : widget.onListen,
                  icon: Icon(
                    widget.isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                  ),
                  label: Text(
                    widget.isRecording ? 'Stop & transcribe' : 'Listen',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _hasText && !widget.isProcessing
                      ? () => widget.onSpeak(_controller.text.trim())
                      : null,
                  icon: const Icon(Icons.volume_up_rounded),
                  label: Text(widget.isProcessing ? 'Working…' : 'Speak text'),
                ),
                OutlinedButton.icon(
                  key: const Key('show-in-gsl-button'),
                  onPressed: _hasText && !widget.isProcessing
                      ? () => widget.onShowInGsl(_controller.text.trim())
                      : null,
                  icon: const Icon(Icons.sign_language_rounded),
                  label: const Text('Show in GSL'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
