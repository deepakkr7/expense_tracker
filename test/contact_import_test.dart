import 'package:expense_tracker/data/models/friend_model.dart';
import 'package:expense_tracker/data/repositories/friend_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reimporting a contact updates its record instead of duplicating it',
    () async {
      final db = FakeFirebaseFirestore();
      final repo = FriendRepository(firestore: db);
      FriendModel contact(String name) => FriendModel(
        id: '',
        userId: 'u',
        friendId: 'contact:device-42',
        name: name,
        email: 'friend@example.com',
        addedAt: DateTime(2026),
      );
      await repo.addFriend(contact('First name'));
      await repo.addFriend(contact('Updated name'));
      final snapshot = await db
          .collection('expense_tracker/users/users/u/friends')
          .get();
      expect(snapshot.docs, hasLength(1));
      expect(snapshot.docs.single.data()['name'], 'Updated name');
    },
  );
}
