import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';

import 'transcript.dart';

// All AI goes through Gemini, using Firebase AI Logic (Gemini Developer API).
// gemini-3.8-flash: understands audio, free tier (no Blaze plan needed).
const String geminiModel = 'gemini-3.8-flash';

GenerativeModel gemini() {
  return FirebaseAI.googleAI().generativeModel(model: geminiModel);
}

const String transcribePrompt = '''
Transcribe this lecture recording word for word, in the language that is spoken.
Write only what is said: no summary, no comments, no headings.
Start a new paragraph about every minute, or when the topic changes.
Begin every paragraph on a new line with the time it starts, like [03:12].
If nobody speaks in the recording, reply with exactly: NO SPEECH''';

// Gemini must be told what kind of audio file it receives.
String mimeTypeFor(String path) {
  final name = path.toLowerCase();
  if (name.endsWith('.m4a') || name.endsWith('.mp4')) {
    return 'audio/mp4';
  } else if (name.endsWith('.mp3')) {
    return 'audio/mpeg';
  } else if (name.endsWith('.wav')) {
    return 'audio/wav';
  } else if (name.endsWith('.aac')) {
    return 'audio/aac';
  } else if (name.endsWith('.flac')) {
    return 'audio/flac';
  } else if (name.endsWith('.ogg') || name.endsWith('.opus')) {
    return 'audio/opus';
  } else if (name.endsWith('.webm')) {
    return 'audio/webm';
  } else {
    return 'audio/mpeg';
  }
}

// Sends the audio file to Gemini and returns the transcript.
// The answer arrives in pieces (a stream), so onProgress can show the
// number of words received so far.
Future<String> transcribe(
  String audioPath,
  void Function(int words) onProgress,
) async {
  final bytes = await File(audioPath).readAsBytes();
  final prompt = TextPart(transcribePrompt);
  final audio = InlineDataPart(mimeTypeFor(audioPath), bytes);

  String transcript = '';
  final pieces = gemini().generateContentStream([
    Content.multi([prompt, audio]),
  ]);
  await for (final piece in pieces) {
    transcript = transcript + (piece.text ?? '');
    onProgress(countWords(transcript));
  }

  transcript = transcript.trim();
  if (transcript.isEmpty || transcript == 'NO SPEECH') {
    throw Exception('No speech was found in this recording.');
  }
  return transcript;
}

// Turns an error into a sentence the student understands.
String aiErrorMessage(Object error) {
  if (error is QuotaExceeded) {
    return 'The free AI limit was reached. Wait a minute, then tap Retry.';
  } else if (error is ServiceApiNotEnabled) {
    return 'Firebase AI Logic is not enabled for this Firebase project yet.';
  } else if (error.toString().contains('SocketException')) {
    // no connection: the phone could not reach the server
    return 'No internet. The recording is kept on your phone. '
        'Tap Retry when you are back online.';
  } else if (error.toString().contains('App Check') ||
      error.toString().contains('firebase_app_check') ||
      error.toString().contains('Too many attempts')) {
    return 'App Check attestation limit reached. Ensure App Check enforcement is OFF in Firebase Console -> App Check, then tap Retry.';
  } else if (error is ServerException) {
    return 'The AI service had a problem: ${error.message}';
  } else {
    return error.toString().replaceFirst('Exception: ', '');
  }
}

class SummaryResult {
  SummaryResult({
    required this.overview,
    required this.keyPoints,
    required this.examQuestions,
  });

  final String overview;
  final List<String> keyPoints;
  final List<Map<String, dynamic>> examQuestions;
}

const String summarizePrompt = '''
You are an expert AI tutor. Analyze the following lecture transcript and generate a JSON response.
Return ONLY a valid JSON object (no extra commentary, markdown, or code block backticks) with the exact keys:
"overview": (a clear 2-3 sentence overview summary of the lecture),
"keyPoints": (a JSON list of strings representing 3-6 core takeaways/key points from the lecture),
"examQuestions": (a JSON list of 3 objects, each having "question" (string), "options" (list of 4 string options), "answer" (the correct option string matching one of the options), and "explanation" (a short explanation)).

Lecture Transcript:
''';

// Retries an operation with exponential backoff if Gemini hits free tier rate limits (429 / QuotaExceeded).
Future<T> withRetry<T>(Future<T> Function() fn, {int maxAttempts = 3}) async {
  int attempt = 0;
  while (true) {
    attempt++;
    try {
      return await fn();
    } catch (e) {
      if ((e is QuotaExceeded || e.toString().contains('RESOURCE_EXHAUSTED')) &&
          attempt < maxAttempts) {
        await Future.delayed(Duration(seconds: attempt * 2));
      } else {
        rethrow;
      }
    }
  }
}

// Sends the transcript text to Gemini to generate summary, key points, and exam questions.
Future<SummaryResult> summarize(String transcript) async {
  return withRetry(() async {
    final prompt = TextPart('$summarizePrompt\n$transcript');
    final response = await gemini().generateContent([
      Content.multi([prompt]),
    ]);

    String text = response.text ?? '';
    text = text.trim();

    // Strip code block markers if present
    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    text = text.trim();

    try {
      final Map<String, dynamic> data = jsonDecode(text);
      final String overview = data['overview'] ?? 'No overview available.';

      final List<String> keyPoints = (data['keyPoints'] as List? ?? [])
          .map((e) => e.toString())
          .toList();

      final List<Map<String, dynamic>> examQuestions =
          (data['examQuestions'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();

      return SummaryResult(
        overview: overview,
        keyPoints: keyPoints,
        examQuestions: examQuestions,
      );
    } catch (e) {
      return SummaryResult(
        overview: text.isNotEmpty ? text : 'Summary generated.',
        keyPoints: const ['Review the full transcript for details.'],
        examQuestions: const [],
      );
    }
  });
}

const String askPrompt = '''
You are an expert AI tutor helping a student understand their lecture.
Answer the student's question clearly, accurately, and concisely based on the lecture transcript below.
If the information is not in the transcript, provide a helpful answer using general knowledge while noting that it was not explicitly mentioned in the lecture.

Lecture Transcript:
''';

// Answers a student's question about the lecture using Gemini.
Future<String> askQuestion(String transcript, String question) async {
  return withRetry(() async {
    final promptText = '$askPrompt\n$transcript\n\nStudent Question: $question';
    final response = await gemini().generateContent([
      Content.text(promptText),
    ]);

    final text = response.text?.trim() ?? '';
    if (text.isEmpty) {
      throw Exception('Could not generate an answer. Please try asking again.');
    }
    return text;
  });
}

// --- PART 7: FLASHCARDS ---

class FlashcardItem {
  FlashcardItem({
    required this.front,
    required this.back,
    this.isMastered = false,
  });

  final String front;
  final String back;
  bool isMastered;

  Map<String, dynamic> toJson() => {
        'front': front,
        'back': back,
        'isMastered': isMastered,
      };

  factory FlashcardItem.fromJson(Map<String, dynamic> json) => FlashcardItem(
        front: json['front'] ?? '',
        back: json['back'] ?? '',
        isMastered: json['isMastered'] ?? false,
      );
}

const String flashcardsPrompt = '''
You are an expert educator. Create 6 to 10 high-quality flashcards to help a student study and memorize key concepts from the lecture transcript below.
Respond ONLY with a valid JSON array of objects, with no markdown code blocks, formatting, or comments.
Each object in the array must have exactly two keys:
- "front": A clear question, key term, or prompt (short and focused).
- "back": A concise, clear answer, definition, or explanation.

Format example:
[
  {"front": "What is POLA?", "back": "Principle of Least Astonishment - design software so user expectations are met."},
  {"front": "Define Encapsulation", "back": "Bundling data and methods that operate on that data within one unit."}
]

Lecture Transcript:
''';

// Generates a deck of flashcards from the lecture transcript and summary using Gemini.
Future<List<FlashcardItem>> generateFlashcards(
    String transcript, String summary) async {
  return withRetry(() async {
    final promptText =
        '$flashcardsPrompt\n$transcript\n\nSummary overview: $summary';
    final response = await gemini().generateContent([
      Content.text(promptText),
    ]);

    String text = response.text?.trim() ?? '';

    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    text = text.trim();

    try {
      final List<dynamic> list = jsonDecode(text);
      return list
          .map((e) => FlashcardItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((item) => item.front.isNotEmpty && item.back.isNotEmpty)
          .toList();
    } catch (e) {
      return [
        FlashcardItem(
          front: 'Main Lecture Theme',
          back: summary.isNotEmpty ? summary : 'Review the full transcript for details.',
        ),
      ];
    }
  });
}
