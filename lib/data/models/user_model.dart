import 'package:equatable/equatable.dart';

class UserModel extends Equatable {
  final String id;
  final String email;
  final String name;
  final String? photoUrl;
  final double monthlyIncome;
  final double savingsGoal;
  final double? spendingLimit;
  final double baseMonthlyIncome;
  final double lastEnteredIncome;
  final int financialSchemaVersion;

  double get effectiveSpendingLimit => spendingLimit ?? 0;
  bool get needsLimitConfirmation => spendingLimit == null;
  final Map<String, double> budgetLimits;
  final DateTime? lastIncomeSetMonth;
  final DateTime? lastMonthReviewCompleted;
  final bool incomeSetupCompleted;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.name,
    this.photoUrl,
    this.monthlyIncome = 0.0,
    this.savingsGoal = 0.0,
    this.spendingLimit,
    this.baseMonthlyIncome = 0.0,
    this.lastEnteredIncome = 0.0,
    this.financialSchemaVersion = 2,
    this.budgetLimits = const {},
    this.lastIncomeSetMonth,
    this.lastMonthReviewCompleted,
    this.incomeSetupCompleted = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'photoUrl': photoUrl,
      'monthlyIncome': monthlyIncome,
      'savingsGoal': savingsGoal,
      if (spendingLimit != null) 'spendingLimit': spendingLimit,
      'financialSchemaVersion': financialSchemaVersion,
      'budgetLimits': budgetLimits,
      'lastIncomeSetMonth': lastIncomeSetMonth?.toIso8601String(),
      'lastMonthReviewCompleted': lastMonthReviewCompleted?.toIso8601String(),
      'incomeSetupCompleted': incomeSetupCompleted,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final now = DateTime.now();
    final key = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final months = map['incomeMonths'] as Map?;
    final current = months?[key] as Map?;
    final opening = (current?['openingMinor'] as num? ?? 0) / 100;
    final recorded = (current?['recordedMinor'] as num? ?? 0) / 100;
    return UserModel(
      id: map['id'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? '',
      photoUrl: map['photoUrl'],
      monthlyIncome: months == null
          ? (map['monthlyIncome'] ?? 0.0).toDouble()
          : opening + recorded,
      baseMonthlyIncome: months == null
          ? (map['monthlyIncome'] ?? 0.0).toDouble()
          : opening,
      lastEnteredIncome:
          (map['lastEnteredIncome'] ?? map['monthlyIncome'] ?? 0.0).toDouble(),
      savingsGoal: (map['savingsGoal'] ?? 0.0).toDouble(),
      spendingLimit: (map['spendingLimit'] as num?)?.toDouble(),
      financialSchemaVersion: map['financialSchemaVersion'] as int? ?? 1,
      budgetLimits: Map<String, double>.from(map['budgetLimits'] ?? {}),
      lastIncomeSetMonth: map['lastIncomeSetMonth'] != null
          ? DateTime.parse(map['lastIncomeSetMonth'])
          : null,
      lastMonthReviewCompleted: map['lastMonthReviewCompleted'] != null
          ? DateTime.parse(map['lastMonthReviewCompleted'])
          : null,
      incomeSetupCompleted:
          map['incomeSetupCompleted'] as bool? ??
          (map['lastIncomeSetMonth'] != null),
      createdAt: DateTime.parse(map['createdAt']),
    );
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? name,
    String? photoUrl,
    double? monthlyIncome,
    double? savingsGoal,
    double? spendingLimit,
    Map<String, double>? budgetLimits,
    DateTime? lastIncomeSetMonth,
    DateTime? lastMonthReviewCompleted,
    bool? incomeSetupCompleted,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      photoUrl: photoUrl ?? this.photoUrl,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      savingsGoal: savingsGoal ?? this.savingsGoal,
      spendingLimit: spendingLimit ?? this.spendingLimit,
      baseMonthlyIncome: baseMonthlyIncome,
      lastEnteredIncome: lastEnteredIncome,
      financialSchemaVersion: spendingLimit != null
          ? 2
          : financialSchemaVersion,
      budgetLimits: budgetLimits ?? this.budgetLimits,
      lastIncomeSetMonth: lastIncomeSetMonth ?? this.lastIncomeSetMonth,
      lastMonthReviewCompleted:
          lastMonthReviewCompleted ?? this.lastMonthReviewCompleted,
      incomeSetupCompleted: incomeSetupCompleted ?? this.incomeSetupCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    email,
    name,
    photoUrl,
    monthlyIncome,
    savingsGoal,
    spendingLimit,
    baseMonthlyIncome,
    lastEnteredIncome,
    financialSchemaVersion,
    budgetLimits,
    lastIncomeSetMonth,
    lastMonthReviewCompleted,
    incomeSetupCompleted,
    createdAt,
  ];
}
