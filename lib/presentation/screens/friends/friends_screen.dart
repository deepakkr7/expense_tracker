import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/friend_provider.dart';
import '../../../providers/group_provider.dart';
import '../../../data/models/friend_model.dart';
import '../../../core/theme/app_theme.dart';
import 'create_group_screen.dart';
import '../../widgets/load_error_view.dart';
import '../../../core/utils/user_message.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isImporting = false;
  String _friendQuery = '';
  String _groupQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadData();
    });
  }

  void _loadData() {
    final authProvider = context.read<AuthProvider>();
    final friendProvider = context.read<FriendProvider>();
    final groupProvider = context.read<GroupProvider>();

    if (authProvider.currentUser != null) {
      friendProvider.loadFriends(authProvider.currentUser!.id);
      groupProvider.loadGroups(authProvider.currentUser!.id);
    }
  }

  Future<void> _importContacts() async {
    setState(() => _isImporting = true);

    try {
      final friendProvider = context.read<FriendProvider>();
      final authProvider = context.read<AuthProvider>();
      final contacts = await friendProvider.importContacts();

      if (!mounted) return;

      // Show contact selection dialog
      final selectedContacts = await showDialog<List<Contact>>(
        context: context,
        builder: (context) => _ContactSelectionDialog(
          contacts: contacts,
          existingIds: friendProvider.friends.map((f) => f.friendId).toSet(),
          existingEmails: friendProvider.friends
              .map((f) => f.email.trim().toLowerCase())
              .where((email) => email.isNotEmpty)
              .toSet(),
        ),
      );

      if (selectedContacts != null && selectedContacts.isNotEmpty) {
        var imported = 0;
        for (final contact in selectedContacts) {
          if (!mounted || authProvider.currentUser == null) break;
          await friendProvider.addFriendFromContact(
            authProvider.currentUser!.id,
            contact,
          );
          imported++;
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$imported friends added'),
              backgroundColor: AppTheme.successColor,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        if (e.toString().toLowerCase().contains('denied')) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Allow contacts to import friends.'),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: openAppSettings,
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                userMessage(
                  e,
                  "Couldn't load your contacts. Try again, or add friends by email.",
                ),
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Friends & Groups'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Friends'),
            Tab(text: 'Groups'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildFriendsTab(), _buildGroupsTab()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isImporting
            ? null
            : (_tabController.index == 0 ? _importContacts : _createGroup),
        icon: Icon(_tabController.index == 0 ? Icons.contacts : Icons.add),
        label: Text(
          _tabController.index == 0 ? 'Import Contacts' : 'New Group',
        ),
        backgroundColor: AppTheme.primaryColor,
      ),
    );
  }

  Widget _buildFriendsTab() {
    final friendProvider = context.watch<FriendProvider>();

    if (_isImporting) {
      return Center(child: CircularProgressIndicator());
    }

    if (friendProvider.isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (friendProvider.loadFailed) {
      return LoadErrorView(what: 'friends', onRetry: _loadData);
    }

    if (friendProvider.friends.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 80,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(height: 16),
            Text(
              'No Friends Yet',
              style: TextStyle(
                fontSize: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Import contacts to add friends',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final filtered = friendProvider.friends
        .where(
          (friend) =>
              friend.name.toLowerCase().contains(_friendQuery) ||
              friend.email.toLowerCase().contains(_friendQuery),
        )
        .toList();
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, AppTheme.fabClearance),
      itemCount: filtered.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search friends',
            ),
            onChanged: (value) =>
                setState(() => _friendQuery = value.trim().toLowerCase()),
          );
        }
        if (index == 1) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              filtered.isEmpty
                  ? 'No matching friends'
                  : '${filtered.length} friends',
            ),
          );
        }
        final friend = filtered[index - 2];
        return Card(
          margin: EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.primaryColor,
              child: Text(
                friend.name.substring(0, 1).toUpperCase(),
                style: TextStyle(color: Colors.white),
              ),
            ),
            title: Text(friend.name),
            subtitle: friend.email.isNotEmpty ? Text(friend.email) : null,
            trailing: IconButton(
              tooltip: 'Remove ${friend.name}',
              icon: Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deleteFriend(friend),
            ),
          ),
        );
      },
    );
  }

  Widget _buildGroupsTab() {
    final groupProvider = context.watch<GroupProvider>();

    if (groupProvider.isLoading) {
      return Center(child: CircularProgressIndicator());
    }

    if (groupProvider.loadFailed) {
      return LoadErrorView(what: 'groups', onRetry: _loadData);
    }

    if (groupProvider.groups.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.group_outlined,
              size: 80,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(height: 16),
            Text(
              'No Groups Yet',
              style: TextStyle(
                fontSize: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Create a group to organize friends',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final filtered = groupProvider.groups
        .where((group) => group.name.toLowerCase().contains(_groupQuery))
        .toList();
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, AppTheme.fabClearance),
      itemCount: filtered.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search groups',
            ),
            onChanged: (value) =>
                setState(() => _groupQuery = value.trim().toLowerCase()),
          );
        }
        if (index == 1) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              filtered.isEmpty
                  ? 'No matching groups'
                  : '${filtered.length} groups',
            ),
          );
        }
        final group = filtered[index - 2];
        return Card(
          margin: EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: Text(group.emoji ?? '👥', style: TextStyle(fontSize: 32)),
            title: Text(group.name),
            subtitle: Text('${group.memberIds.length} members'),
            trailing: IconButton(
              tooltip: 'Delete ${group.name}',
              icon: Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deleteGroup(group.id),
            ),
          ),
        );
      },
    );
  }

  void _createGroup() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CreateGroupScreen()),
    );
  }

  Future<void> _deleteFriend(FriendModel friend) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Friend?'),
        content: Text('Remove ${friend.name} from your friends?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final authProvider = context.read<AuthProvider>();
      final friendProvider = context.read<FriendProvider>();

      await friendProvider.removeFriend(
        authProvider.currentUser!.id,
        friend.id,
      );

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Friend removed')));
      }
    }
  }

  Future<void> _deleteGroup(String groupId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Group?'),
        content: Text('This action cannot be undone'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final authProvider = context.read<AuthProvider>();
      final groupProvider = context.read<GroupProvider>();

      await groupProvider.deleteGroup(authProvider.currentUser!.id, groupId);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Group deleted')));
      }
    }
  }
}

// Contact selection dialog
class _ContactSelectionDialog extends StatefulWidget {
  final List<Contact> contacts;
  final Set<String> existingIds;
  final Set<String> existingEmails;

  const _ContactSelectionDialog({
    required this.contacts,
    required this.existingIds,
    required this.existingEmails,
  });

  @override
  State<_ContactSelectionDialog> createState() =>
      _ContactSelectionDialogState();
}

class _ContactSelectionDialogState extends State<_ContactSelectionDialog> {
  final Set<String> _selectedIds = {};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final contacts =
        widget.contacts
            .where(
              (contact) =>
                  !widget.existingIds.contains('contact:${contact.id}') &&
                  !contact.emails.any(
                    (email) => widget.existingEmails.contains(
                      email.address.trim().toLowerCase(),
                    ),
                  ) &&
                  (contact.displayName.toLowerCase().contains(_query) ||
                      contact.emails.any(
                        (email) => email.address.toLowerCase().contains(_query),
                      )),
            )
            .toList()
          ..sort(
            (a, b) => a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            ),
          );
    return AlertDialog(
      title: const Text('Import contacts'),
      content: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.sizeOf(context).height * 0.55,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search name or email',
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: contacts.length,
                itemBuilder: (context, index) {
                  final contact = contacts[index];
                  final isSelected = _selectedIds.contains(contact.id);

                  return CheckboxListTile(
                    title: Text(contact.displayName),
                    subtitle: contact.emails.isNotEmpty
                        ? Text(contact.emails.first.address)
                        : null,
                    value: isSelected,
                    onChanged: (value) {
                      setState(() {
                        if (value == true) {
                          _selectedIds.add(contact.id);
                        } else {
                          _selectedIds.remove(contact.id);
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _selectedIds.isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  widget.contacts
                      .where((contact) => _selectedIds.contains(contact.id))
                      .toList(),
                ),
          child: Text('Import (${_selectedIds.length})'),
        ),
      ],
    );
  }
}
