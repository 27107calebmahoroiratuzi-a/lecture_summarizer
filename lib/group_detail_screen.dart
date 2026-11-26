import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'database.dart';
import 'format.dart';
import 'theme.dart';

class GroupDetailScreen extends StatefulWidget {
  const GroupDetailScreen({super.key, required this.group});

  final Group group;

  @override
  State<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends State<GroupDetailScreen> {
  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void copyInviteCode() {
    Clipboard.setData(ClipboardData(text: widget.group.inviteCode));
    showMessage('Invite code ${widget.group.inviteCode} copied to clipboard!');
  }

  Future<void> confirmLeave() async {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Leave ${widget.group.name}?'),
          content: const Text(
            'You will no longer see shared lecture summaries in this group.',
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
                await leaveGroup(widget.group);
                if (mounted) {
                  Navigator.pop(context);
                  showMessage('Left ${widget.group.name}');
                }
              },
              child: const Text('Leave Group'),
            ),
          ],
        );
      },
    );
  }

  void openShareLectureSheet() {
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
                        'No ready lecture summaries to share.\nSummarize a lecture first!',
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
                      'Share a Lecture Summary',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    for (final lecture in lectures)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            lecture.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${courses[lecture.courseId] ?? 'Course'} · ${shortDate(lecture.date)}',
                            style: const TextStyle(color: textGrey, fontSize: 13),
                          ),
                          trailing: const Icon(Icons.share, color: primary),
                          onTap: () async {
                            Navigator.pop(sheetContext);
                            final courseName = courses[lecture.courseId] ?? 'Course';
                            await shareLectureToGroup(
                              widget.group,
                              lecture,
                              courseName,
                            );
                            if (mounted) {
                              showMessage('Shared "${lecture.title}" to group!');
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

  void showFullSummary(SharedSummary share) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(share.title),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${share.courseName} · Shared by ${share.sharedBy}',
                  style: const TextStyle(color: textGrey, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Text(
                  share.summary.isNotEmpty
                      ? share.summary
                      : 'No summary text available.',
                  style: const TextStyle(fontSize: 14, height: 1.45),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget header() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.group.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              InkWell(
                onTap: copyInviteCode,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: primarySoft,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.copy, size: 14, color: primary),
                      const SizedBox(width: 4),
                      Text(
                        'Code: ${widget.group.inviteCode}',
                        style: const TextStyle(
                          color: primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (widget.group.description.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              widget.group.description,
              style: const TextStyle(color: textGrey, fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }

  Widget sharesTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: groupShares(widget.group.id).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final shares = snapshot.data!.docs
            .map((doc) => SharedSummary.fromDoc(doc))
            .toList();

        // Sort newest first
        shares.sort((a, b) => b.sharedAt.compareTo(a.sharedAt));

        if (shares.isEmpty) {
          return const Center(
            child: Text(
              'No shared summaries yet.\nTap "Share Summary" below to share one!',
              textAlign: TextAlign.center,
              style: TextStyle(color: textGrey, fontSize: 15),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: shares.length,
          itemBuilder: (context, index) {
            final share = shares[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: () => showFullSummary(share),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              share.title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            shortDate(share.sharedAt),
                            style:
                                const TextStyle(color: textGrey, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${share.courseName} · Shared by ${share.sharedBy}',
                        style:
                            const TextStyle(color: primary, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        share.summary,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget membersTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: groupMembers(widget.group.id).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final members = snapshot.data!.docs
            .map((doc) => GroupMember.fromDoc(doc))
            .toList();

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: members.length,
          itemBuilder: (context, index) {
            final member = members[index];
            final isAdmin = member.role == 'admin';

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isAdmin ? primarySoft : const Color(0xFFE3F5EC),
                  child: Text(
                    initialsOf(member.name),
                    style: TextStyle(
                      color: isAdmin ? primary : success,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(
                  member.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  member.email,
                  style: const TextStyle(color: textGrey, fontSize: 13),
                ),
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isAdmin ? primarySoft : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isAdmin ? 'Admin' : 'Member',
                    style: TextStyle(
                      color: isAdmin ? primary : textGrey,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              icon: const Icon(Icons.exit_to_app),
              tooltip: 'Leave Group',
              onPressed: confirmLeave,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.share),
          label: const Text('Share Summary'),
          onPressed: openShareLectureSheet,
        ),
        body: Column(
          children: [
            header(),
            Container(
              color: Colors.white,
              child: const TabBar(
                labelColor: primary,
                unselectedLabelColor: textGrey,
                indicatorColor: primary,
                tabs: [
                  Tab(text: 'Shared Summaries'),
                  Tab(text: 'Members'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  sharesTab(),
                  membersTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
