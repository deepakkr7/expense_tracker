import 'package:expense_tracker/data/models/savings_transfer_model.dart';
import 'package:expense_tracker/presentation/widgets/savings_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('savings history shows the year only for past years', (
    tester,
  ) async {
    final year = DateTime.now().year;
    SavingsTransferModel transfer(String id, DateTime date) =>
        SavingsTransferModel(
          id: id,
          goalId: 'g',
          goalName: 'Trip',
          amountMinor: 50000,
          isWithdrawal: false,
          date: date,
        );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SavingsHistory(
              loaded: true,
              transfers: [
                transfer('a', DateTime(year, 3, 2, 10)),
                transfer('b', DateTime(year - 1, 12, 20, 18, 30)),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Mar 2 · 10:00 AM'), findsOneWidget);
    expect(find.text('Dec 20, ${year - 1} · 6:30 PM'), findsOneWidget);
  });
}
