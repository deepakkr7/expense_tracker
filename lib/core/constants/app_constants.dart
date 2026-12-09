import 'package:flutter/material.dart';

class AppConstants {
  static const debtRepaymentCategory = 'Debt Repayment';
  static const List<String> budgetCategories = [
    ...expenseCategories,
    debtRepaymentCategory,
  ];

  // Expense Categories
  static const List<String> expenseCategories = [
    'Food & Dining',
    'Travel & Transport',
    'Rent/EMI',
    'Entertainment',
    'Loans',
    'Recharge & Bills',
    'Shopping',
    'Healthcare',
    'Education',
    'Others',
  ];

  // Category Icons
  static const Map<String, IconData> categoryIcons = {
    'Food & Dining': Icons.restaurant,
    'Travel & Transport': Icons.directions_car,
    'Rent/EMI': Icons.home,
    'Entertainment': Icons.movie,
    'Loans': Icons.account_balance,
    'Recharge & Bills': Icons.receipt,
    'Shopping': Icons.shopping_bag,
    'Healthcare': Icons.local_hospital,
    'Education': Icons.school,
    'Others': Icons.category,
  };

  // Category Colors
  static const Map<String, Color> categoryColors = {
    'Food & Dining': Color(0xFFFF6B6B),
    'Travel & Transport': Color(0xFF4ECDC4),
    'Rent/EMI': Color(0xFF95E1D3),
    'Entertainment': Color(0xFFF38181),
    'Loans': Color(0xFFAA96DA),
    'Recharge & Bills': Color(0xFFFCBF49),
    'Shopping': Color(0xFFEE6C4D),
    'Healthcare': Color(0xFF06FFA5),
    'Education': Color(0xFF118AB2),
    'Others': Color(0xFF9E9E9E),
  };
}
