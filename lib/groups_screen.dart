import 'package:flutter/material.dart';

import 'database.dart';
import 'group_detail_screen.dart';
import 'theme.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  String search = '';

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  List<Group> filter(List<Group> groups) {
    final word = search.trim().toLowerCase();
    if (word.isEmpty) return groups;
    return groups
        .where((g) =>
            g.name.toLowerCase().contains(word) ||
            g.description.toLowerCase().contains(word) ||
            g.inviteCode.toLowerCase().contains(word))
        .toList();
  }

  void openCreateGroupDialog() {
    final nameController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Create Study Group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Group Name',
                  hintText: 'Mobile Dev Study Club',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'Sharing notes for Flutter lectures',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  showMessage('Type the group name');
                  return;
                }
                Navigator.pop(dialogContext);
                try {
                  await createGroup(name, descController.text.trim());
                  if (mounted) {
                    showMessage('Group "$name" created!');
                  }
                } catch (e) {
                  if (mounted) {
                    showMessage(e.toString().replaceFirst('Exception: ', ''));
                  }
                }
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  void openJoinGroupDialog() {
    final codeController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Join Study Group'),
          content: TextField(
            controller: codeController,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Invite Code',
              hintText: 'e.g. ABC123',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
              onPressed: () async {
                final code = codeController.text.trim();
                if (code.isEmpty) {
                  showMessage('Enter the 6-character invite code');
                  return;
                }
                Navigator.pop(dialogContext);
                try {
                  await joinGroupWithCode(code);
                  if (mounted) {
                    showMessage('Joined group successfully!');
                  }
                } catch (e) {
                  if (mounted) {
                    showMessage(e.toString().replaceFirst('Exception: ', ''));
                  }
                }
              },
              child: const Text('Join'),
            ),
          ],
        );
      },
    );
  }

  Widget groupCard(Group group, int index) {
    final colour = index % 4;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tileBackgrounds[colour],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            initialsOf(group.name),
            style: TextStyle(
              color: tileLetters[colour],
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          group.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (group.description.isNotEmpty)
              Text(
                group.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: textGrey, fontSize: 13),
              ),
            Text(
              '${group.memberCount} member${group.memberCount == 1 ? '' : 's'} · Code: ${group.inviteCode}',
              style: const TextStyle(color: primary, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right, color: textGrey),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => GroupDetailScreen(group: group),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: StreamBuilder<List<Group>>(
        stream: myGroupsStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Could not load groups.\n${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final groups = snapshot.data!;
          final shown = filter(groups);

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Study groups',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    icon: const Icon(Icons.login, size: 16),
                    label: const Text('Join', style: TextStyle(fontSize: 13)),
                    onPressed: openJoinGroupDialog,
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    icon: const Icon(Icons.add),
                    tooltip: 'Create group',
                    onPressed: openCreateGroupDialog,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search groups',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) {
                  setState(() {
                    search = value;
                  });
                },
              ),
              const SizedBox(height: 14),
              if (groups.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Text(
                    'You are not in any study groups yet.\nTap + to create one or Join with a code.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textGrey, fontSize: 15),
                  ),
                ),
              for (int i = 0; i < shown.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: groupCard(shown[i], i),
                ),
            ],
          );
        },
      ),
    );
  }
}
