import 'package:expense_tracker/data/models/split_expense_model.dart';
import 'package:expense_tracker/data/models/friend_model.dart';
import 'package:expense_tracker/data/repositories/friend_repository.dart';
import 'package:expense_tracker/presentation/screens/split_expenses/split_expense_detail_screen.dart';
import 'package:expense_tracker/providers/friend_provider.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('split details remain visible with no saved friends', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = FakeFirebaseFirestore();
    final provider = FriendProvider(
      repository: FriendRepository(firestore: db),
    );
    final expense = SplitExpenseModel(
      id: 's',
      expenseId: 'e',
      creatorId: 'u',
      totalAmount: 100,
      category: 'General',
      description: 'Dinner',
      date: DateTime(2026),
      splits: const {'deleted-id': 50},
      settled: const {'deleted-id': false},
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<FriendProvider>.value(
        value: provider,
        child: MaterialApp(home: SplitExpenseDetailScreen(expense: expense)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Former friend'), findsOneWidget);
    expect(find.text('Settle'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await db
        .doc('expense_tracker/users/users/u/friends/other')
        .set(
          FriendModel(
            id: 'other',
            userId: 'u',
            friendId: 'contact:other',
            name: 'Someone else',
            email: '',
            addedAt: DateTime(2026),
          ).toMap(),
        );
    provider.loadFriends('u');
    await tester.pumpAndSettle();
    expect(find.text('Former friend'), findsOneWidget);
    expect(find.text('Someone else'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
