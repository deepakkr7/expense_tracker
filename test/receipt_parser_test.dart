import 'package:expense_tracker/data/services/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('receipt totals', () {
    final cases = <String, double?>{
      'STORE\nSubtotal ₹1,500.00\nDiscount ₹265.44\nGrand Total ₹1,234.56\nCash ₹2,000.00\nChange ₹765.44':
          1234.56,
      'Subtotal: 900\nCGST: 45\nSGST: 45\nTOTAL: 990.00': 990,
      'Total 1500\nAmount Payable: Rs. 1,234.56': 1234.56,
      'Total amount: INR 1,23,456.78': 123456.78,
      'Net Total: 1,234,567.89': 1234567.89,
      'GRAND TOTAL\n₹1,234.56\nCash Tendered\n₹2,000.00': 1234.56,
      'Total: 1,234.56 INR': 1234.56,
      'Total: Rs. 250/-': 250,
      'Item A ₹20.00\nItem B ₹30.00': null,
      'Amount: 100\nTotal: 90': 90,
      'Total: 100\nTotal: 200': null,
      'Total: 100\nTotal: 100': 100,
      'Subtotal ₹100\nTax ₹5\nCash ₹200\nChange ₹95': null,
      'Cash tendered\n₹500\nChange\n₹200': null,
      '₹1,234.56': 1234.56,
      'Total: 1,234.567': null,
      'Total: 12,34.56': null,
      'Bill No: 123456\nGSTIN 123456789012345': null,
      'TOTAL ITEMS: 12\nTotal: 100.50': 100.50,
    };
    for (final entry in cases.entries) {
      test(entry.key.replaceAll('\n', ' / '), () {
        expect(ReceiptParser.amount(entry.key), entry.value);
      });
    }
  });

  group('receipt dates', () {
    final cases = <String, DateTime?>{
      'Date: 2026-10-25': DateTime(2026, 10, 25),
      'Date: 25/10/2026 14:30': DateTime(2026, 10, 25),
      'Date: 25.10.2026': DateTime(2026, 10, 25),
      'Date: 25-10-26': DateTime(2026, 10, 25),
      'Date: 04/05/2026': DateTime(2026, 5, 4),
      'Date: 29/02/2024': DateTime(2024, 2, 29),
      'Date: 29/02/2025': null,
      'Date: 31/04/2026': null,
      'Date: 00/10/2026': null,
      'Date: 25/13/2026': null,
      'Date: 31/02/2026\nDate: 28/02/2026': DateTime(2026, 2, 28),
      'Invoice Date\n2026/10/25': DateTime(2026, 10, 25),
      '25 Oct 2026': DateTime(2026, 10, 25),
      '25-October-26': DateTime(2026, 10, 25),
      'October 25, 2026': DateTime(2026, 10, 25),
      'Expiry: 25/12/2027\nInvoice Date: 25/10/2026': DateTime(2026, 10, 25),
      'Due date: 25/12/2026\n25/10/2026': DateTime(2026, 10, 25),
      'Expiry date\n25/12/2027': null,
      'Ref: A2026-10-25B': null,
      'Date: 2026-02-31': null,
      'Date: 25/10/20261': null,
      '25/09/2026\nBill Date: 25/10/2026': DateTime(2026, 10, 25),
    };
    for (final entry in cases.entries) {
      test(entry.key.replaceAll('\n', ' / '), () {
        expect(ReceiptParser.date(entry.key), entry.value);
      });
    }
  });
}
