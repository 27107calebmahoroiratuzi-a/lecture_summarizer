import 'dart:math';

import 'package:flutter/material.dart';

import 'ai.dart';
import 'database.dart';
import 'theme.dart';

class StudyDeckScreen extends StatefulWidget {
  const StudyDeckScreen({super.key, required this.deck});

  final FlashcardDeck deck;

  @override
  State<StudyDeckScreen> createState() => _StudyDeckScreenState();
}

class _StudyDeckScreenState extends State<StudyDeckScreen> {
  late List<FlashcardItem> cards;
  int currentIndex = 0;
  bool showBack = false;

  @override
  void initState() {
    super.initState();
    cards = widget.deck.cards
        .map((c) => FlashcardItem(
              front: c.front,
              back: c.back,
              isMastered: c.isMastered,
            ))
        .toList();
  }

  void flipCard() {
    setState(() {
      showBack = !showBack;
    });
  }

  void markCard(bool mastered) {
    setState(() {
      cards[currentIndex].isMastered = mastered;
      showBack = false;
      if (currentIndex < cards.length - 1) {
        currentIndex++;
      } else {
        showCompletionDialog();
      }
    });
    updateDeckMastery(widget.deck, cards);
  }

  void restartDeck() {
    setState(() {
      currentIndex = 0;
      showBack = false;
    });
  }

  void showCompletionDialog() {
    final masteredCount = cards.where((c) => c.isMastered).length;
    final total = cards.length;
    final percent = ((masteredCount / total) * 100).round();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Column(
            children: [
              Icon(Icons.emoji_events, size: 54, color: primary),
              SizedBox(height: 8),
              Text(
                'Deck Completed!',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'You mastered $masteredCount of $total cards ($percent%)',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: masteredCount / total,
                backgroundColor: primarySoft,
                color: primary,
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            OutlinedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                restartDeck();
              },
              child: const Text('Review Again'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pop(context);
              },
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  Widget cardWidget(FlashcardItem item) {
    return GestureDetector(
      onTap: flipCard,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) {
          final rotate = Tween(begin: pi, end: 0.0).animate(animation);
          return AnimatedBuilder(
            animation: rotate,
            child: child,
            builder: (context, child) {
              final isUnder = (ValueKey(showBack) != child?.key);
              var value = isUnder ? min(rotate.value, pi / 2) : rotate.value;
              return Transform(
                transform: Matrix4.rotationY(value),
                alignment: Alignment.center,
                child: child,
              );
            },
          );
        },
        child: Container(
          key: ValueKey(showBack),
          width: double.infinity,
          height: 340,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: showBack ? Colors.white : primarySoft,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: showBack ? primary : primarySoft,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(15),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: showBack ? primary : primary.withAlpha(38),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      showBack ? 'ANSWER / DEFINITION' : 'QUESTION / CONCEPT',
                      style: TextStyle(
                        color: showBack ? Colors.white : primary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (item.isMastered)
                    const Row(
                      children: [
                        Icon(Icons.check_circle, size: 16, color: success),
                        SizedBox(width: 4),
                        Text(
                          'Mastered',
                          style: TextStyle(
                            color: success,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Text(
                      showBack ? item.back : item.front,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: showBack ? 18 : 22,
                        fontWeight:
                            showBack ? FontWeight.w500 : FontWeight.bold,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.touch_app, size: 16, color: textGrey),
                  const SizedBox(width: 6),
                  Text(
                    showBack
                        ? 'Tap card to view question'
                        : 'Tap card to reveal answer',
                    style: const TextStyle(color: textGrey, fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.deck.title)),
        body: const Center(child: Text('No flashcards in this deck.')),
      );
    }

    final currentCard = cards[currentIndex];
    final masteredCount = cards.where((c) => c.isMastered).length;
    final total = cards.length;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.deck.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              widget.deck.courseName,
              style: const TextStyle(fontSize: 12, color: textGrey),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Card ${currentIndex + 1} of $total',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: textGrey,
                        ),
                      ),
                      Text(
                        '$masteredCount Mastered',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (currentIndex + 1) / total,
                    backgroundColor: Colors.grey.shade200,
                    color: primary,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: cardWidget(currentCard),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: recordingRed),
                        foregroundColor: recordingRed,
                      ),
                      icon: const Icon(Icons.close),
                      label: const Text('Still Learning'),
                      onPressed: () => markCard(false),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: success,
                      ),
                      icon: const Icon(Icons.check),
                      label: const Text('Mastered!'),
                      onPressed: () => markCard(true),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
