import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'ai.dart';

// Everything private is stored under the signed-in user:
//   users/{uid}                  name, email, createdAt
//   users/{uid}/courses/{id}     name, createdAt
//   users/{uid}/lectures/{id}    courseId, title, date, durationSeconds, consent,
//                                status, audioPath, audioBytes, imported, createdAt
// The audio itself is NOT uploaded: audioPath points to the file on this phone.

class Course {
  Course({required this.id, required this.name});

  final String id;
  final String name;

  static Course fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return Course(id: doc.id, name: data['name'] ?? '');
  }
}

String myId() {
  return FirebaseAuth.instance.currentUser!.uid;
}

DocumentReference<Map<String, dynamic>> myUserDoc() {
  return FirebaseFirestore.instance.collection('users').doc(myId());
}

CollectionReference<Map<String, dynamic>> myCourses() {
  return myUserDoc().collection('courses');
}

Future<void> saveNewUser(String name, String email) async {
  await myUserDoc().set({
    'name': name,
    'email': email,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

Future<void> addCourse(String name) async {
  await myCourses().add({
    'name': name,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

Future<void> deleteCourse(Course course) async {
  await myCourses().doc(course.id).delete();
}

class Lecture {
  Lecture({
    required this.id,
    required this.courseId,
    required this.title,
    required this.date,
    required this.durationSeconds,
    required this.status,
    required this.audioPath,
    required this.audioBytes,
    required this.lecturerAgreed,
    required this.classOnly,
    this.transcript = '',
    this.words = 0,
    this.summary = '',
    this.keyPoints = const [],
    this.examQuestions = const [],
  });

  final String id;
  final String courseId;
  final String title;
  final DateTime date;
  final int durationSeconds;
  // 'recorded' -> 'transcribing' -> 'transcribed' (Part 3) -> 'ready' (Part 4)
  final String status;
  final String audioPath; // '' once the audio was deleted after transcription
  final int audioBytes;
  final bool lecturerAgreed;
  final bool classOnly;
  final String transcript;
  final int words;
  final String summary;
  final List<String> keyPoints;
  final List<Map<String, dynamic>> examQuestions;

  static Lecture fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};

    DateTime date = DateTime.now();
    if (data['date'] is Timestamp) {
      date = (data['date'] as Timestamp).toDate();
    }

    Map<String, dynamic> consent = {};
    if (data['consent'] is Map) {
      consent = Map<String, dynamic>.from(data['consent']);
    }

    List<String> keyPoints = [];
    if (data['keyPoints'] is List) {
      keyPoints =
          (data['keyPoints'] as List).map((e) => e.toString()).toList();
    }

    List<Map<String, dynamic>> examQuestions = [];
    if (data['examQuestions'] is List) {
      examQuestions = (data['examQuestions'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }

    return Lecture(
      id: doc.id,
      courseId: data['courseId'] ?? '',
      title: data['title'] ?? '',
      date: date,
      durationSeconds: data['durationSeconds'] ?? 0,
      status: data['status'] ?? 'recorded',
      audioPath: data['audioPath'] ?? '',
      audioBytes: data['audioBytes'] ?? 0,
      lecturerAgreed: consent['lecturerAgreed'] ?? false,
      classOnly: consent['classOnly'] ?? false,
      transcript: data['transcript'] ?? '',
      words: data['words'] ?? 0,
      summary: data['summary'] ?? '',
      keyPoints: keyPoints,
      examQuestions: examQuestions,
    );
  }
}

CollectionReference<Map<String, dynamic>> myLectures() {
  return myUserDoc().collection('lectures');
}

Query<Map<String, dynamic>> lecturesOf(Course course) {
  return myLectures().where('courseId', isEqualTo: course.id);
}

// Not awaited on purpose: Firestore keeps the write on the phone and uploads it
// when there is internet, so saving still works in a lecture hall with no signal.
// Returns the new lecture, so the app can go straight to processing it.
Lecture saveLecture({
  required Course course,
  required String title,
  required DateTime date,
  required int durationSeconds,
  required String audioPath,
  required int audioBytes,
  required bool lecturerAgreed,
  required bool classOnly,
  required bool imported,
}) {
  final doc = myLectures().doc(); // a new document with a new id
  doc.set({
    'courseId': course.id,
    'title': title,
    'date': Timestamp.fromDate(date),
    'durationSeconds': durationSeconds,
    'consent': {
      'lecturerAgreed': lecturerAgreed,
      'classOnly': classOnly,
      'givenAt': FieldValue.serverTimestamp(),
    },
    'status': 'recorded',
    'audioPath': audioPath,
    'audioBytes': audioBytes,
    'imported': imported,
    'createdAt': FieldValue.serverTimestamp(),
  });

  return Lecture(
    id: doc.id,
    courseId: course.id,
    title: title,
    date: date,
    durationSeconds: durationSeconds,
    status: 'recorded',
    audioPath: audioPath,
    audioBytes: audioBytes,
    lecturerAgreed: lecturerAgreed,
    classOnly: classOnly,
  );
}

void setStatus(Lecture lecture, String status) {
  myLectures().doc(lecture.id).update({'status': status});
}

// Saves the transcript and forgets the audio file (it is deleted next).
void saveTranscript(Lecture lecture, String transcript, int words) {
  myLectures().doc(lecture.id).update({
    'transcript': transcript,
    'words': words,
    'status': 'transcribed',
    'audioPath': '',
    'transcribedAt': FieldValue.serverTimestamp(),
  });
}

// Saves the summary, key points, and exam questions, transitioning status to 'ready'.
void saveSummary(Lecture lecture, SummaryResult result) {
  myLectures().doc(lecture.id).update({
    'summary': result.overview,
    'keyPoints': result.keyPoints,
    'examQuestions': result.examQuestions,
    'status': 'ready',
    'summarizedAt': FieldValue.serverTimestamp(),
  });
}

// Removes the details from Firestore and the audio file from the phone.
Future<void> deleteLecture(Lecture lecture) async {
  final file = File(lecture.audioPath);
  if (lecture.audioPath != '' && await file.exists()) {
    await file.delete();
  }
  myLectures()
      .doc(lecture.id)
      .delete(); // not awaited, same reason as saveLecture
}

// "Mobile Programming" -> "MP", "Networks" -> "NE"
String initialsOf(String name) {
  final words = name.trim().split(' ');
  String initials = '';

  for (final word in words) {
    if (word.isNotEmpty && initials.length < 2) {
      initials = initials + word[0];
    }
  }

  if (initials.length == 1 && words[0].length > 1) {
    initials = words[0].substring(0, 2);
  }
  return initials.toUpperCase();
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.createdAt,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime createdAt;

  static ChatMessage fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    DateTime date = DateTime.now();
    if (data['createdAt'] is Timestamp) {
      date = (data['createdAt'] as Timestamp).toDate();
    }
    return ChatMessage(
      id: doc.id,
      text: data['text'] ?? '',
      isUser: data['isUser'] ?? false,
      createdAt: date,
    );
  }
}

CollectionReference<Map<String, dynamic>> chatMessagesOf(Lecture lecture) {
  return myLectures().doc(lecture.id).collection('questions');
}

Future<void> sendQuestion(Lecture lecture, String text, String answer) async {
  final col = chatMessagesOf(lecture);
  final now = DateTime.now();
  await col.add({
    'text': text,
    'isUser': true,
    'createdAt': Timestamp.fromDate(now),
  });
  await col.add({
    'text': answer,
    'isUser': false,
    'createdAt': Timestamp.fromDate(now.add(const Duration(milliseconds: 1))),
  });
}

// --- PART 6: STUDY GROUPS ---

String generateInviteCode() {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final rnd = Random();
  return String.fromCharCodes(
    Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
  );
}

class Group {
  Group({
    required this.id,
    required this.name,
    required this.description,
    required this.inviteCode,
    required this.createdBy,
    required this.memberCount,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String description;
  final String inviteCode;
  final String createdBy;
  final int memberCount;
  final DateTime createdAt;

  static Group fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    DateTime date = DateTime.now();
    if (data['createdAt'] is Timestamp) {
      date = (data['createdAt'] as Timestamp).toDate();
    }
    return Group(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      inviteCode: data['inviteCode'] ?? '',
      createdBy: data['createdBy'] ?? '',
      memberCount: data['memberCount'] ?? 1,
      createdAt: date,
    );
  }
}

class GroupMember {
  GroupMember({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.joinedAt,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final DateTime joinedAt;

  static GroupMember fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    DateTime date = DateTime.now();
    if (data['joinedAt'] is Timestamp) {
      date = (data['joinedAt'] as Timestamp).toDate();
    }
    return GroupMember(
      id: doc.id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      role: data['role'] ?? 'member',
      joinedAt: date,
    );
  }
}

class SharedSummary {
  SharedSummary({
    required this.id,
    required this.lectureId,
    required this.title,
    required this.courseName,
    required this.summary,
    required this.sharedBy,
    required this.sharedAt,
  });

  final String id;
  final String lectureId;
  final String title;
  final String courseName;
  final String summary;
  final String sharedBy;
  final DateTime sharedAt;

  static SharedSummary fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    DateTime date = DateTime.now();
    if (data['sharedAt'] is Timestamp) {
      date = (data['sharedAt'] as Timestamp).toDate();
    }
    return SharedSummary(
      id: doc.id,
      lectureId: data['lectureId'] ?? '',
      title: data['title'] ?? '',
      courseName: data['courseName'] ?? '',
      summary: data['summary'] ?? '',
      sharedBy: data['sharedBy'] ?? '',
      sharedAt: date,
    );
  }
}

CollectionReference<Map<String, dynamic>> allGroups() {
  return FirebaseFirestore.instance.collection('groups');
}

CollectionReference<Map<String, dynamic>> myJoinedGroups() {
  return myUserDoc().collection('joinedGroups');
}

CollectionReference<Map<String, dynamic>> groupMembers(String groupId) {
  return allGroups().doc(groupId).collection('members');
}

CollectionReference<Map<String, dynamic>> groupShares(String groupId) {
  return allGroups().doc(groupId).collection('shares');
}

Stream<List<Group>> myGroupsStream() {
  return myJoinedGroups().snapshots().asyncMap((snapshot) async {
    List<Group> list = [];
    for (final doc in snapshot.docs) {
      final groupId = doc.id;
      try {
        final groupDoc = await allGroups()
            .doc(groupId)
            .get(const GetOptions(source: Source.serverAndCache));
        if (groupDoc.exists) {
          list.add(Group.fromDoc(groupDoc));
        }
      } catch (_) {
        // If offline and not cached yet, skip or use cached data
      }
    }
    return list;
  }).handleError((error) {
    return <Group>[];
  });
}

Future<void> createGroup(String name, String description) async {
  DocumentSnapshot<Map<String, dynamic>>? userDoc;
  try {
    userDoc =
        await myUserDoc().get(const GetOptions(source: Source.serverAndCache));
  } catch (_) {}

  final userName = userDoc?.data()?['name'] ?? 'Student';
  final userEmail =
      userDoc?.data()?['email'] ?? FirebaseAuth.instance.currentUser?.email ?? '';

  final code = generateInviteCode();
  final doc = allGroups().doc();

  doc.set({
    'name': name,
    'description': description,
    'inviteCode': code,
    'createdBy': myId(),
    'memberCount': 1,
    'createdAt': FieldValue.serverTimestamp(),
  });

  groupMembers(doc.id).doc(myId()).set({
    'name': userName,
    'email': userEmail,
    'role': 'admin',
    'joinedAt': FieldValue.serverTimestamp(),
  });

  myJoinedGroups().doc(doc.id).set({
    'joinedAt': FieldValue.serverTimestamp(),
  });
}

Future<void> joinGroupWithCode(String code) async {
  final query = await allGroups()
      .where('inviteCode', isEqualTo: code.trim().toUpperCase())
      .limit(1)
      .get(const GetOptions(source: Source.serverAndCache));

  if (query.docs.isEmpty) {
    throw Exception('No group found with code "${code.toUpperCase()}". Check your connection if offline.');
  }

  final groupDoc = query.docs.first;
  final groupId = groupDoc.id;

  DocumentSnapshot<Map<String, dynamic>>? userDoc;
  try {
    userDoc =
        await myUserDoc().get(const GetOptions(source: Source.serverAndCache));
  } catch (_) {}

  final userName = userDoc?.data()?['name'] ?? 'Student';
  final userEmail =
      userDoc?.data()?['email'] ?? FirebaseAuth.instance.currentUser?.email ?? '';

  DocumentSnapshot<Map<String, dynamic>>? memberDoc;
  try {
    memberDoc = await groupMembers(groupId)
        .doc(myId())
        .get(const GetOptions(source: Source.serverAndCache));
  } catch (_) {}

  if (memberDoc == null || !memberDoc.exists) {
    groupMembers(groupId).doc(myId()).set({
      'name': userName,
      'email': userEmail,
      'role': 'member',
      'joinedAt': FieldValue.serverTimestamp(),
    });

    groupDoc.reference.update({
      'memberCount': FieldValue.increment(1),
    });
  }

  myJoinedGroups().doc(groupId).set({
    'joinedAt': FieldValue.serverTimestamp(),
  });
}

Future<void> shareLectureToGroup(
  Group group,
  Lecture lecture,
  String courseName,
) async {
  DocumentSnapshot<Map<String, dynamic>>? userDoc;
  try {
    userDoc =
        await myUserDoc().get(const GetOptions(source: Source.serverAndCache));
  } catch (_) {}

  final userName = userDoc?.data()?['name'] ?? 'Student';

  groupShares(group.id).add({
    'lectureId': lecture.id,
    'title': lecture.title,
    'courseName': courseName,
    'summary': lecture.summary,
    'sharedBy': userName,
    'sharedAt': FieldValue.serverTimestamp(),
  });
}

Future<void> leaveGroup(Group group) async {
  groupMembers(group.id).doc(myId()).delete();
  myJoinedGroups().doc(group.id).delete();
  allGroups().doc(group.id).update({
    'memberCount': FieldValue.increment(-1),
  });
}

// --- PART 7: FLASHCARDS ---

class FlashcardDeck {
  FlashcardDeck({
    required this.id,
    required this.lectureId,
    required this.title,
    required this.courseId,
    required this.courseName,
    required this.cards,
    required this.createdAt,
  });

  final String id;
  final String lectureId;
  final String title;
  final String courseId;
  final String courseName;
  final List<FlashcardItem> cards;
  final DateTime createdAt;

  int get masteredCount => cards.where((c) => c.isMastered).length;
  int get totalCount => cards.length;
  double get progress => totalCount == 0 ? 0 : masteredCount / totalCount;

  static FlashcardDeck fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    DateTime date = DateTime.now();
    if (data['createdAt'] is Timestamp) {
      date = (data['createdAt'] as Timestamp).toDate();
    }

    final rawCards = (data['cards'] as List? ?? []);
    final cards = rawCards
        .map((c) => FlashcardItem.fromJson(Map<String, dynamic>.from(c as Map)))
        .toList();

    return FlashcardDeck(
      id: doc.id,
      lectureId: data['lectureId'] ?? '',
      title: data['title'] ?? '',
      courseId: data['courseId'] ?? '',
      courseName: data['courseName'] ?? '',
      cards: cards,
      createdAt: date,
    );
  }
}

CollectionReference<Map<String, dynamic>> myFlashcards() {
  return myUserDoc().collection('flashcards');
}

Stream<List<FlashcardDeck>> myFlashcardDecksStream() {
  return myFlashcards()
      .snapshots()
      .map((snapshot) {
        final list = snapshot.docs
            .map((doc) => FlashcardDeck.fromDoc(doc))
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      })
      .handleError((_) => <FlashcardDeck>[]);
}

Future<void> generateAndSaveFlashcards(
  Lecture lecture,
  String courseName,
) async {
  final cards = await generateFlashcards(lecture.transcript, lecture.summary);
  final doc = myFlashcards().doc(lecture.id);

  await doc.set({
    'lectureId': lecture.id,
    'title': lecture.title,
    'courseId': lecture.courseId,
    'courseName': courseName,
    'cards': cards.map((c) => c.toJson()).toList(),
    'createdAt': FieldValue.serverTimestamp(),
  });
}

Future<void> updateDeckMastery(
  FlashcardDeck deck,
  List<FlashcardItem> cards,
) async {
  await myFlashcards().doc(deck.id).update({
    'cards': cards.map((c) => c.toJson()).toList(),
  });
}

Future<void> deleteDeck(FlashcardDeck deck) async {
  await myFlashcards().doc(deck.id).delete();
}
