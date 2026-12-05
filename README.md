<div align="center">

  <img src="lib/assets/banner.png" alt="Lecture Summariser Banner" width="100%" />

  <br/><br/>

  [![Download APK](https://img.shields.io/badge/Download_APK-v1.0.0-1A5235?style=for-the-badge&logo=android&logoColor=white)](https://github.com/27107calebmahoroiratuzi-a/lecture_summarizer/raw/refs/heads/master/lecture_summarizer_v1.0.3.apk)
  [![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)](https://flutter.dev)
  [![Firebase](https://img.shields.io/badge/Firebase-039BE5?style=for-the-badge&logo=Firebase&logoColor=white)](https://firebase.google.com)
  [![Gemini AI](https://img.shields.io/badge/Gemini_AI-8E75B2?style=for-the-badge&logo=google&logoColor=white)](https://ai.google.dev)

  ---

  <p align="center">
    <a href="https://github.com/27107calebmahoroiratuzi-a/lecture_summarizer/raw/refs/heads/master/lecture_summarizer_v1.0.3.apk">
      <img src="https://img.shields.io/badge/DIRECT_DOWNLOAD-APK_v1.0.0-2E7D32?style=for-the-badge&logo=google-drive&logoColor=white" alt="Download Direct APK" width="280"/>
    </a>
  </p>

  **[📥 Click Here to Download Lecture Summariser APK](https://drive.google.com/file/d/1lXPwnc-SDPvR5q9SbRW1lZNeSpIUHsHY/view?usp=sharing)**

</div>

---

## 🌟 Overview

**Lecture Summariser** is a modern Flutter mobile application powered by **Firebase** and **Google's Gemini 3.8 Flash AI**. It revolutionizes how university students capture, process, and revise lectures.

Simply record class audio or import saved audio files — the app automatically generates word-for-word transcriptions, executive summaries, practice exam questions, interactive Q&A study assistance, collaborative study group feeds, and 3D flashcard decks!

---

## 🚀 Key Features

### 🎙️ 1. Audio Recording & Word-for-Word AI Transcription
- **Live Audio Capture:** High-quality AAC mono recording with live decibel audio waveform visualization and screen wakelock.
- **Audio File Import:** Import `.mp3`, `.m4a`, or `.wav` files directly from your phone.
- **Word-for-Word Transcription:** Powered by **Gemini AI**, generating timestamped paragraphs with keyword search.

### 📝 2. AI Executive Summaries & Practice Exam Questions
- **Structured Overview:** Clear executive summaries and key takeaway bullet points.
- **Practice Exam Questions:** AI-generated multiple choice and short answer questions with interactive answer reveals.

### 🤖 3. Interactive "Ask AI" Tutor
- **Contextual Q&A:** Chat directly with an AI tutor that knows your exact lecture transcript.
- **Persistent Chat History:** Saved securely in Cloud Firestore for anytime review.
- **Suggested Prompts:** One-tap chips like *"Summarize in 3 bullet points"* or *"What will be on the exam?"*.

### 👥 4. Study Groups & Shared Summaries
- **Group Collaboration:** Create or join study groups using unique 6-character invite codes (e.g. `MD1024`).
- **Shared Feed:** Share lecture summaries with group classmates.
- **Member Management:** Roster with Admin and Member roles.

### 🎴 5. Interactive 3D AI Flashcards
- **Automatic Deck Generation:** Generate 6–10 concept flashcards per lecture with 1 tap.
- **Interactive 3D Card Flip:** Tap to flip between Question/Concept and Answer/Definition.
- **Mastery Tracking:** Mark cards as *Mastered* or *Still Learning* with real-time progress bars.

---

## 📸 App Screen Previews

| **Courses Dashboard** | **Lecture Summary** | **Ask AI Tutor** |
|:---:|:---:|:---:|
| <img src="screenshots/courses.png" width="230" alt="Courses Screen"/> | <img src="screenshots/summary.png" width="230" alt="Summary View"/> | <img src="screenshots/ask_ai.png" width="230" alt="Ask AI View"/> |

| **Study Groups Feed** | **Interactive Flashcards** | **Audio Recording** |
|:---:|:---:|:---:|
| <img src="screenshots/groups.png" width="230" alt="Groups Screen"/> | <img src="screenshots/flashcards.png" width="230" alt="Flashcards View"/> | <img src="screenshots/recording.png" width="230" alt="Recording View"/> |

---

<div align="center">
  <h3>🎥 Full App Video Walkthrough (2:30 min)</h3>
  <video src="https://github.com/user-attachments/assets/41ac0d35-3f03-4ae5-bcdb-77bfd1242bb8" width="100%" controls></video>
</div>

## 📖 How to Use

1. **Sign Up / Log In:** Create your account securely with Email & Password.
2. **Create a Course:** Add your active university courses (e.g. *Mobile Programming*, *Database Systems*).
3. **Record or Import a Lecture:**
   - Tap **Record Lecture** to capture audio live in class with decibel visualizer.
   - Or tap **Import Audio** to upload a saved audio file.
4. **View AI Transcript & Summary:**
   - Watch Gemini transcribe your audio word-for-word.
   - Read the structured AI summary and test yourself on practice exam questions.
5. **Ask Questions:** Open the **Ask** tab to ask the AI tutor anything about the lecture.
6. **Study Flashcards:** Switch to the **Flashcards** tab, tap **Generate Deck**, and flip through cards to track your mastery.
7. **Collaborate in Groups:** Create a study group, share your invite code with friends, and post your lecture summaries to the group feed.

---

## 🛠️ Tech Stack & Architecture

- **Frontend:** [Flutter](https://flutter.dev) (Dart SDK ^3.13.5), Material 3 Design
- **Authentication:** [Firebase Auth](https://firebase.google.com/docs/auth)
- **Database & Storage:** [Cloud Firestore](https://firebase.google.com/docs/firestore)
- **AI Engine:** [Firebase AI Logic](https://firebase.google.com/docs/ai-logic) (`firebase_ai`) running **`gemini-3.8-flash`**
- **Audio Processing:** [`record`](https://pub.dev/packages/record) & [`wakelock_plus`](https://pub.dev/packages/wakelock_plus)

---

## 🛠️ Developer Setup & Installation

1. **Clone the Repository:**
   ```bash
   git clone https://github.com/your-username/lecture_summarizer.git
   cd lecture_summarizer
   ```

2. **Install Dependencies:**
   ```bash
   flutter pub get
   ```

3. **Configure Firebase:**
   Ensure `google-services.json` (Android) and `GoogleService-Info.plist` (iOS) are placed in their respective directories.

4. **Run the App:**
   ```bash
   flutter run
   ```

5. **Build Standalone APK:**
   ```bash
   flutter build apk --release
   ```
   *Output file:* `build/app/outputs/flutter-apk/lecture_summarizer.apk`

---

<div align="center">

  ### 📲 Download Latest Version
  [![Download APK](https://img.shields.io/badge/Download_Lecture_Summariser-v1.0.0-1A5235?style=for-the-badge&logo=android&logoColor=white)](https://drive.google.com/file/d/1lXPwnc-SDPvR5q9SbRW1lZNeSpIUHsHY/view?usp=sharing)

  *Made with ❤️ for students everywhere.*
  
***AUTHOR MAHORO CALEB 27107***
</div>
