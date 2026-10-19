import 'package:flutter/material.dart';

import '../../../core/widgets/page_layout.dart';
import '../data/ghana_nlp_speech_service.dart';
import '../data/http_gsl_recognition_service.dart';
import '../domain/conversation_message.dart';
import '../domain/speech_service.dart';
import 'widgets/conversation_transcript.dart';
import 'widgets/gsl_dictionary_panel.dart';
import 'widgets/sign_camera_panel.dart';
import 'widgets/speech_composer.dart';

enum CommunicationMode { speechAndText, sign }

enum SignMode { dictionary, camera }

class CommunicationScreen extends StatefulWidget {
  const CommunicationScreen({super.key});

  @override
  State<CommunicationScreen> createState() => _CommunicationScreenState();
}

class _CommunicationScreenState extends State<CommunicationScreen> {
  var _mode = CommunicationMode.speechAndText;
  var _signMode = SignMode.dictionary;
  var _gslQuery = '';
  final SpeechService _speechService = GhanaNlpSpeechService();
  final _gslService = HttpGslRecognitionService();
  final _messages = <ConversationMessage>[];
  var _inputLanguage = 'eng';
  var _outputLanguage = 'twi';
  var _isRecording = false;
  var _isProcessing = false;

  static const _languages = <String, String>{
    'eng': 'English',
    'twi': 'Twi',
    'gaa': 'Ga',
    'dag': 'Dagbani',
    'ewe': 'Ewe',
  };

  Map<String, String> get _availableOutputLanguages {
    if (_inputLanguage == 'eng') return _languages;
    return {
      'eng': _languages['eng']!,
      _inputLanguage: _languages[_inputLanguage]!,
    };
  }

  void _selectInputLanguage(String value) {
    setState(() {
      _inputLanguage = value;
      if (!_availableOutputLanguages.containsKey(_outputLanguage)) {
        _outputLanguage = value == 'eng' ? 'twi' : 'eng';
      }
    });
  }

  @override
  void dispose() {
    _speechService.dispose();
    _gslService.close();
    super.dispose();
  }

  void _addMessage(
    String text, {
    ConversationSpeaker speaker = ConversationSpeaker.me,
  }) {
    setState(() {
      _messages.add(
        ConversationMessage(
          text: text,
          speaker: speaker,
          createdAt: DateTime.now(),
        ),
      );
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(label: 'Got it', onPressed: () {}),
        ),
      );
  }

  void _showInGsl(String text) {
    setState(() {
      _gslQuery = text;
      _signMode = SignMode.dictionary;
      _mode = CommunicationMode.sign;
    });
  }

  Future<void> _speak(String text) async {
    setState(() => _isProcessing = true);
    try {
      final translated = await _speechService.translateAndSpeak(
        text: text,
        sourceLanguage: _inputLanguage,
        targetLanguage: _outputLanguage,
      );
      if (translated.isNotEmpty) {
        _addMessage(translated, speaker: ConversationSpeaker.other);
        _showMessage('Translated and playing speech.');
      }
    } on SpeechServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Unable to generate speech. Check your connection.');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _speakSign(String text) async {
    _addMessage(text);
    setState(() => _isProcessing = true);
    try {
      await _speechService.translateAndSpeak(
        text: text,
        sourceLanguage: 'eng',
        targetLanguage: _outputLanguage,
      );
    } on SpeechServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Unable to speak the sign. Check your connection.');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _toggleListening() async {
    if (_isProcessing) return;
    if (!_isRecording) {
      try {
        await _speechService.startListening();
        if (mounted) {
          setState(() => _isRecording = true);
          _showMessage('Listening… Tap Stop when you finish speaking.');
        }
      } on SpeechServiceException catch (error) {
        _showMessage(error.message);
      } catch (_) {
        _showMessage('Unable to start the microphone.');
      }
      return;
    }

    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });
    try {
      final transcription = await _speechService.stopAndTranscribe(
        language: _inputLanguage,
      );
      _addMessage(transcription, speaker: ConversationSpeaker.other);
      if (_inputLanguage == 'eng' && transcription.trim().isNotEmpty) {
        _showInGsl(transcription);
      }
    } on SpeechServiceException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage(
        'Unable to transcribe the recording. Check your connection.',
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageLayout(
      title: 'Communicate',
      subtitle:
          'Use speech, text, or sign tools for clear, two-way communication.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<CommunicationMode>(
            segments: const [
              ButtonSegment(
                value: CommunicationMode.speechAndText,
                icon: Icon(Icons.record_voice_over_rounded),
                label: Text('Speech & text'),
              ),
              ButtonSegment(
                value: CommunicationMode.sign,
                icon: Icon(Icons.sign_language_rounded),
                label: Text('Sign'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (selection) {
              setState(() => _mode = selection.first);
            },
            showSelectedIcon: false,
          ),
          const SizedBox(height: 24),
          if (_mode == CommunicationMode.speechAndText) ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final fields = [
                  _LanguageField(
                    key: const Key('input-language-field'),
                    label: 'Input language',
                    value: _inputLanguage,
                    languages: _languages,
                    onChanged: _isRecording || _isProcessing
                        ? null
                        : _selectInputLanguage,
                  ),
                  _LanguageField(
                    key: const Key('output-language-field'),
                    label: 'Output language',
                    value: _outputLanguage,
                    languages: _availableOutputLanguages,
                    onChanged: _isRecording || _isProcessing
                        ? null
                        : (value) => setState(() => _outputLanguage = value),
                  ),
                ];
                if (constraints.maxWidth < 600) {
                  return Column(
                    children: [
                      fields.first,
                      const SizedBox(height: 12),
                      fields.last,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: fields.first),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(Icons.arrow_forward_rounded),
                    ),
                    Expanded(child: fields.last),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            SpeechComposer(
              onSend: _addMessage,
              onListen: _toggleListening,
              onSpeak: _speak,
              onShowInGsl: _showInGsl,
              isRecording: _isRecording,
              isProcessing: _isProcessing,
            ),
            const SizedBox(height: 24),
            ConversationTranscript(
              messages: _messages,
              onClear: _messages.isEmpty
                  ? null
                  : () => setState(_messages.clear),
            ),
          ] else ...[
            SegmentedButton<SignMode>(
              segments: const [
                ButtonSegment(
                  value: SignMode.dictionary,
                  icon: Icon(Icons.video_library_rounded),
                  label: Text('Dictionary'),
                ),
                ButtonSegment(
                  value: SignMode.camera,
                  icon: Icon(Icons.videocam_rounded),
                  label: Text('Camera — Experimental'),
                ),
              ],
              selected: {_signMode},
              showSelectedIcon: false,
              onSelectionChanged: (selection) {
                setState(() => _signMode = selection.first);
              },
            ),
            const SizedBox(height: 16),
            if (_signMode == SignMode.dictionary)
              GslDictionaryPanel(
                key: ValueKey('gsl-dictionary-$_gslQuery'),
                initialQuery: _gslQuery,
              )
            else
              SignCameraPanel(
                recognitionService: _gslService,
                onSpeak: _speakSign,
              ),
          ],
        ],
      ),
    );
  }
}

class _LanguageField extends StatelessWidget {
  const _LanguageField({
    required this.label,
    required this.value,
    required this.languages,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String value;
  final Map<String, String> languages;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$value-${languages.keys.join(',')}'),
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.language_rounded),
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final language in languages.entries)
          DropdownMenuItem(value: language.key, child: Text(language.value)),
      ],
      onChanged: onChanged == null
          ? null
          : (value) {
              if (value != null) onChanged!(value);
            },
    );
  }
}
