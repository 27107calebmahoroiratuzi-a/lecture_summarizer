import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'ai.dart';
import 'database.dart';
import 'format.dart';
import 'study_deck_screen.dart';
import 'theme.dart';
import 'transcript.dart';

// Screens 07-09: one lecture with three tabs: Summary, Transcript, Ask.
// Part 3 fills the Transcript tab; Parts 4 and 5 fill the other two.
class LectureScreen extends StatelessWidget {
  const LectureScreen({super.key, required this.lectureId});

  final String lectureId;

  Widget tabs() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EAF0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.black,
        unselectedLabelColor: textGrey,
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
        indicator: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(9),
        ),
        tabs: const [
          Tab(text: 'Summary', height: 36),
          Tab(text: 'Transcript', height: 36),
          Tab(text: 'Ask', height: 36),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: myLectures().doc(lectureId).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(
              child: Text('Could not load the lecture.\n${snapshot.error}'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final lecture = Lecture.fromDoc(snapshot.data!);

        final initialIdx = lecture.status == 'ready' ? 0 : 1;

        return DefaultTabController(
          length: 3,
          initialIndex: initialIdx,
          child: Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lecture.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${shortDate(lecture.date)} · ${withCommas(lecture.words)} words',
                    style: const TextStyle(fontSize: 13, color: textGrey),
                  ),
                ],
              ),
              actions: [
                if (lecture.status == 'ready')
                  IconButton(
                    icon: const Icon(Icons.style_outlined),
                    tooltip: 'Study Flashcards',
                    onPressed: () async {
                      try {
                        final deckDoc =
                            await myFlashcards().doc(lecture.id).get();
                        if (deckDoc.exists) {
                          final deck = FlashcardDeck.fromDoc(deckDoc);
                          if (context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    StudyDeckScreen(deck: deck),
                              ),
                            );
                          }
                        } else {
                          final courseDoc =
                              await myCourses().doc(lecture.courseId).get();
                          final courseName =
                              courseDoc.data()?['name'] ?? 'Course';
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Generating flashcards with Gemini...')),
                            );
                          }
                          await generateAndSaveFlashcards(lecture, courseName);
                          final newDeckDoc =
                              await myFlashcards().doc(lecture.id).get();
                          if (newDeckDoc.exists && context.mounted) {
                            final deck = FlashcardDeck.fromDoc(newDeckDoc);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    StudyDeckScreen(deck: deck),
                              ),
                            );
                          }
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
            body: Column(
              children: [
                tabs(),
                Expanded(
                  child: TabBarView(
                    children: [
                      SummaryView(lecture: lecture),
                      TranscriptView(transcript: lecture.transcript),
                      AskView(lecture: lecture),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Screen 08: the transcript in paragraphs, with a search box.
class TranscriptView extends StatefulWidget {
  const TranscriptView({super.key, required this.transcript});

  final String transcript;

  @override
  State<TranscriptView> createState() => _TranscriptViewState();
}

class _TranscriptViewState extends State<TranscriptView> {
  String search = '';

  // Splits the text into pieces and makes the pieces that match the search blue.
  List<TextSpan> highlight(String text) {
    final word = search.trim().toLowerCase();
    if (word.isEmpty) {
      return [TextSpan(text: text)];
    }

    List<TextSpan> pieces = [];
    final lower = text.toLowerCase();
    int start = 0;
    int found = lower.indexOf(word, start);
    while (found != -1) {
      pieces.add(TextSpan(text: text.substring(start, found)));
      pieces.add(
        TextSpan(
          text: text.substring(found, found + word.length),
          style: const TextStyle(color: primary, fontWeight: FontWeight.w600),
        ),
      );
      start = found + word.length;
      found = lower.indexOf(word, start);
    }
    pieces.add(TextSpan(text: text.substring(start)));
    return pieces;
  }

  @override
  Widget build(BuildContext context) {
    final word = search.trim().toLowerCase();

    // Keep only the paragraphs that contain the search word.
    List<Paragraph> shown = [];
    for (final paragraph in splitParagraphs(widget.transcript)) {
      if (paragraph.text.toLowerCase().contains(word)) {
        shown.add(paragraph);
      }
    }

    List<Widget> items = [];
    for (final paragraph in shown) {
      items.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (paragraph.time != '')
                Text(
                  paragraph.time,
                  style: const TextStyle(fontSize: 13, color: textGrey),
                ),
              Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Colors.black,
                  ),
                  children: highlight(paragraph.text),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (widget.transcript.isEmpty) {
      items.add(const Text('This lecture has no transcript yet.'));
    } else if (shown.isEmpty) {
      items.add(Text('"$search" is not in this transcript.'));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      children: [
        TextField(
          decoration: const InputDecoration(
            hintText: 'Search in transcript',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) {
            setState(() {
              search = value;
            });
          },
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: items,
            ),
          ),
        ),
      ],
    );
  }
}

// Screen 07: The summary view showing Overview, Key Points, and Exam Questions.
class SummaryView extends StatelessWidget {
  const SummaryView({super.key, required this.lecture});

  final Lecture lecture;

  @override
  Widget build(BuildContext context) {
    if (lecture.summary.isEmpty && lecture.keyPoints.isEmpty) {
      return const Center(
        child: Text(
          'Summary is not ready yet.',
          style: TextStyle(color: textGrey, fontSize: 16),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (lecture.summary.isNotEmpty) ...[
          const Text(
            'Overview',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            color: primarySoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFC7D2FE)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                lecture.summary,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.45,
                  color: Colors.black87,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (lecture.keyPoints.isNotEmpty) ...[
          const Text(
            'Key Takeaways',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final point in lecture.keyPoints)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 4, right: 10),
                            child: Icon(
                              Icons.check_circle_outline,
                              size: 18,
                              color: primary,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              point,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (lecture.examQuestions.isNotEmpty) ...[
          const Text(
            'Likely Exam Questions',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < lecture.examQuestions.length; i++)
            ExamQuestionCard(
              index: i + 1,
              questionData: lecture.examQuestions[i],
            ),
        ],
      ],
    );
  }
}

class ExamQuestionCard extends StatefulWidget {
  const ExamQuestionCard({
    super.key,
    required this.index,
    required this.questionData,
  });

  final int index;
  final Map<String, dynamic> questionData;

  @override
  State<ExamQuestionCard> createState() => _ExamQuestionCardState();
}

class _ExamQuestionCardState extends State<ExamQuestionCard> {
  String? selectedOption;
  bool showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final question = widget.questionData['question'] ?? '';
    final options = (widget.questionData['options'] as List? ?? [])
        .map((e) => e.toString())
        .toList();
    final correctAnswer = widget.questionData['answer'] ?? '';
    final explanation = widget.questionData['explanation'] ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: primarySoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Q${widget.index}',
                    style: const TextStyle(
                      color: primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    question,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final option in options) ...[
              InkWell(
                onTap: () {
                  setState(() {
                    selectedOption = option;
                    showAnswer = true;
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: showAnswer
                        ? (option == correctAnswer
                            ? const Color(0xFFE3F5EC)
                            : (option == selectedOption
                                ? const Color(0xFFFDE7E8)
                                : Colors.grey.shade100))
                        : (selectedOption == option
                            ? primarySoft
                            : Colors.grey.shade50),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: showAnswer
                          ? (option == correctAnswer
                              ? success
                              : (option == selectedOption
                                  ? recordingRed
                                  : cardBorder))
                          : (selectedOption == option ? primary : cardBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        showAnswer
                            ? (option == correctAnswer
                                ? Icons.check_circle
                                : (option == selectedOption
                                    ? Icons.cancel
                                    : Icons.radio_button_unchecked))
                            : (selectedOption == option
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked),
                        size: 18,
                        color: showAnswer
                            ? (option == correctAnswer
                                ? success
                                : (option == selectedOption
                                    ? recordingRed
                                    : textGrey))
                            : (selectedOption == option ? primary : textGrey),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          option,
                          style: TextStyle(
                            fontSize: 14,
                            color: showAnswer && option == correctAnswer
                                ? success
                                : Colors.black,
                            fontWeight: showAnswer && option == correctAnswer
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (explanation.isNotEmpty && showAnswer) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: textGrey),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        explanation,
                        style: const TextStyle(fontSize: 13, color: textGrey),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!showAnswer && options.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      showAnswer = true;
                    });
                  },
                  child: const Text('Show Answer'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Screen 09: Ask AI view for asking questions about the lecture.
class AskView extends StatefulWidget {
  const AskView({super.key, required this.lecture});

  final Lecture lecture;

  @override
  State<AskView> createState() => _AskViewState();
}

class _AskViewState extends State<AskView> {
  final controller = TextEditingController();
  final scrollController = ScrollController();
  bool busy = false;

  final List<String> suggestions = const [
    'Summarize key terms simply',
    'Give a real-world example',
    'What could be an exam topic?',
  ];

  @override
  void dispose() {
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> submit(String questionText) async {
    final text = questionText.trim();
    if (text.isEmpty || busy) return;

    controller.clear();
    setState(() {
      busy = true;
    });

    try {
      final answer = await askQuestion(widget.lecture.transcript, text);
      await sendQuestion(widget.lecture, text, answer);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        showMessage(aiErrorMessage(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Widget messageBubble(ChatMessage msg) {
    if (msg.isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 40),
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: primary,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(
              msg.text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 40),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Card(
          elevation: 0,
          color: Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomRight: Radius.circular(16),
              bottomLeft: Radius.circular(4),
            ),
            side: BorderSide(color: cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.auto_awesome, color: primary, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    msg.text,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget loadingBubble() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 40),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: cardBorder),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 10),
                Text(
                  'Thinking...',
                  style: TextStyle(fontSize: 13, color: textGrey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget suggestionsList() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final text in suggestions)
          ActionChip(
            backgroundColor: primarySoft,
            side: BorderSide.none,
            labelStyle: const TextStyle(color: primary, fontSize: 13),
            label: Text(text),
            onPressed: () => submit(text),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: chatMessagesOf(widget.lecture)
                .orderBy('createdAt')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text('Error loading questions.\n${snapshot.error}'),
                );
              }

              List<ChatMessage> messages = [];
              if (snapshot.hasData) {
                for (final doc in snapshot.data!.docs) {
                  messages.add(ChatMessage.fromDoc(doc));
                }
              }

              if (messages.isNotEmpty) {
                _scrollToBottom();
              }

              return ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(20),
                children: [
                  if (messages.isEmpty && !busy) ...[
                    const Padding(
                      padding: EdgeInsets.only(top: 20, bottom: 12),
                      child: Text(
                        'Ask anything about this lecture.',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Text(
                      'Tap a suggestion or type your question below:',
                      style: TextStyle(fontSize: 13, color: textGrey),
                    ),
                    const SizedBox(height: 16),
                    suggestionsList(),
                  ],
                  for (final msg in messages) messageBubble(msg),
                  if (busy) loadingBubble(),
                ],
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          color: background,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  decoration: const InputDecoration(
                    hintText: 'Ask a question...',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: submit,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: primary,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.send, color: Colors.white, size: 20),
                onPressed: busy ? null : () => submit(controller.text),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
