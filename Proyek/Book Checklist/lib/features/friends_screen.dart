import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/friend_providers.dart';
import '../../domain/friend.dart';

class FriendsScreen extends ConsumerWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncFriends = ref.watch(friendsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Friends')),
      body: asyncFriends.when(
        data: (friends) => friends.isEmpty
            ? const Center(child: Text('No friends added yet.'))
            : ListView.builder(
                itemCount: friends.length,
                itemBuilder: (context, index) {
                  final friend = friends[index];
                  return ListTile(
                    leading: friend.photoUrl != null
                        ? CircleAvatar(backgroundImage: NetworkImage(friend.photoUrl!))
                        : const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(friend.displayName),
                    subtitle: Text(friend.email),
                    trailing: IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () async {
                        await removeFriend(friend.uid, ref);
                      },
                    ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.person_add),
        label: const Text('Add Friend'),
        onPressed: () => _showAddFriendDialog(context, ref),
      ),
    );
  }

  void _showAddFriendDialog(BuildContext context, WidgetRef ref) {
    final emailController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Friend by Email'),
        content: TextField(
          controller: emailController,
          decoration: const InputDecoration(
            hintText: 'friend@example.com',
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final email = emailController.text.trim();
              if (email.isNotEmpty) {
                try {
                  await addFriendByEmail(email, ref);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed: $e')),
                  );
                }
                Navigator.of(ctx).pop();
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}
