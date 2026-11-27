import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'database.dart';
import 'study_deck_screen.dart';
import 'theme.dart';

class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key});

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  String search = '';
  bool generating = false;

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<FlashcardDeck> filter(List<FlashcardDeck> decks) {
    final word = search.trim().toLowerCase();
    if (word.isEmpty) return decks;
    return decks
        .where((d) =>
            d.title.toLowerCase().contains(word) ||
            d.courseName.toLowerCase().contains(word))
        .toList();
  }

  void openGenerateDeckSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: myCourses().snapshots(),
          builder: (context, courseSnapshot) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: myLectures().where('status', isEqualTo: 'ready').snapshots(),
              builder: (context, lectureSnapshot) {
                if (!courseSnapshot.hasData || !lectureSnapshot.hasData) {
                  return const SizedBox(
                    height: 200,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final courses = {
                  for (final doc in courseSnapshot.data!.docs)
                    doc.id: Course.fromDoc(doc).name
                };

                final lectures = lectureSnapshot.data!.docs
                    .map((doc) => Lecture.fromDoc(doc))
                    .toList();

                if (lectures.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'No ready lectures available.\nSummarize a lecture first!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: textGrey, fontSize: 15),
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Generate AI Flashcard Deck',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose a lecture to generate 6-10 study flashcards using Gemini AI',
                      style: TextStyle(color: textGrey, fontSize: 13),
                    ),
                    const SizedBox(height: 14),
                    for (final lecture in lectures)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            lecture.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            courses[lecture.courseId] ?? 'Course',
                            style: const TextStyle(color: textGrey, fontSize: 13),
                          ),
                          trailing: const Icon(Icons.style, color: primary),
                          onTap: () async {
                            Navigator.pop(sheetContext);
                            final courseName =
                                courses[lecture.courseId] ?? 'Course';
                            setState(() {
                              generating = true;
                            });
                            try {
                              await generateAndSaveFlashcards(
                                lecture,
                                courseName,
                              );
                              if (mounted) {
                                showMessage(
                                    'Flashcard deck generated for "${lecture.title}"!');
                              }
                            } catch (e) {
                              if (mounted) {
                                showMessage('Could not generate flashcards: $e');
                              }
                            } finally {
                              if (mounted) {
                                setState(() {
                                  generating = false;
                                });
                              }
                            }
                          },
                        ),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  void confirmDeleteDeck(FlashcardDeck deck) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Delete ${deck.title} deck?'),
          content: const Text(
            'This will delete this flashcard deck and your study progress.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: recordingRed,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);
                await deleteDeck(deck);
                if (mounted) {
                  showMessage('Deck deleted');
                }
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  Widget deckCard(FlashcardDeck deck) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deck.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        deck.courseName,
                        style: const TextStyle(color: textGrey, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: textGrey),
                  onPressed: () => confirmDeleteDeck(deck),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${deck.cards.length} cards',
                  style: const TextStyle(fontSize: 13, color: textGrey),
                ),
                Text(
                  '${deck.masteredCount} / ${deck.totalCount} Mastered',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: deck.progress,
              backgroundColor: primarySoft,
              color: primary,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  minimumSize: const Size(0, 40),
                ),
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(
                  deck.masteredCount == deck.totalCount && deck.totalCount > 0
                      ? 'Review Deck'
                      : 'Study Deck',
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => StudyDeckScreen(deck: deck),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<List<FlashcardDeck>>(
        stream: myFlashcardDecksStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final decks = snapshot.data!;
          final shown = filter(decks);

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Flashcards',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: const Text('Generate Deck',
                        style: TextStyle(fontSize: 13)),
                    onPressed: generating ? null : openGenerateDeckSheet,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (generating) ...[
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 14),
                        Text(
                          'Generating AI flashcards with Gemini...',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search decks',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) {
                  setState(() {
                    search = value;
                  });
                },
              ),
              const SizedBox(height: 14),
              if (decks.isEmpty && !generating)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Text(
                    'No flashcard decks generated yet.\nTap "Generate Deck" to create AI flashcards from a lecture!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textGrey, fontSize: 15),
                  ),
                ),
              for (final deck in shown) deckCard(deck),
            ],
          );
        },
      ),
    );
  }
}
