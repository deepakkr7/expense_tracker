import 'session_notifier.dart';
import '../data/models/bill_reminder_model.dart';
import '../data/repositories/bill_reminder_repository.dart';
import '../core/services/notification_service.dart';
import '../core/utils/money.dart';
import 'package:intl/intl.dart';

class BillReminderProvider extends SessionNotifier {
  final BillReminderRepository _repository;
  bool _closed = false;

  BillReminderProvider({BillReminderRepository? repository})
    : _repository = repository ?? BillReminderRepository();

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }

  // One live list is the single source for every status, count and total,
  // so the summary can never disagree with the tabs.
  List<BillReminderModel> _bills = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<BillReminderModel> get bills => _bills;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get unpaidBillsCount => _bills.where((b) => b.isActive).length;

  /// Sums amounts in paise.
  static double totalAmount(Iterable<BillReminderModel> bills) =>
      bills.fold<int>(0, (sum, bill) => sum + Money.minor(bill.amount)) / 100;

  // Add bill reminder
  Future<void> addBillReminder(BillReminderModel bill) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _repository.addBillReminder(bill);
      await _scheduleNotification(bill);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Update bill reminder
  Future<void> updateBillReminder(BillReminderModel bill) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _repository.updateBillReminder(bill);
      await _scheduleNotification(bill);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Delete bill reminder
  Future<void> deleteBillReminder(String userId, String billId) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _repository.deleteBillReminder(userId, billId);
      NotificationService().cancelNotification(notificationId(billId));

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Mark bill as paid and optionally create expense
  Future<void> markBillAsPaid(
    BillReminderModel bill,
    String userId, {
    bool createExpense = true,
  }) async {
    try {
      _isLoading = true;
      notifyListeners();

      final next = await _repository.payBill(
        userId,
        bill.id,
        createExpense: createExpense,
      );
      await _scheduleNotification(bill.copyWith(isPaid: true));
      if (next != null) await _scheduleNotification(next);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  /// Stops tracking [bill] (e.g. a cancelled subscription): no payment,
  /// expense, reminder or next occurrence is recorded.
  Future<void> closeBill(BillReminderModel bill) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _repository.closeBill(bill.userId, bill.id);
      await _scheduleNotification(bill.copyWith(isClosed: true));

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  /// Resumes tracking a closed bill and its reminders.
  Future<void> reopenBill(BillReminderModel bill) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _repository.reopenBill(bill.userId, bill.id);
      await _scheduleNotification(bill.copyWith(isClosed: false));

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  // Snooze bill (move due date forward)
  Future<void> snoozeBill(BillReminderModel bill, int days) async {
    final snoozedBill = bill.copyWith(
      dueDate: DateTime(
        bill.dueDate.year,
        bill.dueDate.month,
        bill.dueDate.day + days,
      ),
    );
    await updateBillReminder(snoozedBill);
  }

  // Handle notification scheduling
  Future<void> _scheduleNotification(
    BillReminderModel bill, {
    bool requestPermission = true,
  }) async {
    try {
      if (_closed) return;
      if (!bill.isActive) {
        await NotificationService().cancelNotification(notificationId(bill.id));
        return;
      }

      final reminderDate = bill.reminderDateTime;
      await NotificationService().cancelNotification(notificationId(bill.id));
      if (_closed) return;

      if (reminderDate.isAfter(DateTime.now())) {
        await NotificationService().scheduleBillReminder(
          active: () => !_closed,
          requestPermission: requestPermission,
          id: notificationId(bill.id),
          title: 'Reminder: ${bill.billName}',
          body:
              '${Money.format(bill.amount)} due on ${DateFormat('MMM d, yyyy').format(bill.dueDate)}',
          scheduledDate: reminderDate,
        );
      } else if (DateTime(
        bill.dueDate.year,
        bill.dueDate.month,
        bill.dueDate.day,
        bill.reminderHour,
        bill.reminderMinute,
      ).isAfter(DateTime.now())) {
        await NotificationService().scheduleBillReminder(
          active: () => !_closed,
          requestPermission: requestPermission,
          id: notificationId(bill.id),
          title: 'Bill Due: ${bill.billName}',
          body:
              '${Money.format(bill.amount)} is due on ${DateFormat('MMM d').format(bill.dueDate)}',
          scheduledDate: DateTime(
            bill.dueDate.year,
            bill.dueDate.month,
            bill.dueDate.day,
            bill.reminderHour,
            bill.reminderMinute,
          ),
        );
      }
    } catch (_) {
      /* Keep a successful data save successful. */
    }
  }

  // Stable IDs survive app restarts.
  static int notificationId(String value) {
    var hash = 2166136261;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return hash < 1000 ? hash + 1000 : hash;
  }

  Future<void> refreshReminders() async {
    for (final bill in _bills) {
      if (_closed) return;
      await _scheduleNotification(bill, requestPermission: false);
    }
  }

  // Load all bills
  void loadBills(String userId) {
    watch(
      'stream0',
      _repository
          .getBillRemindersStream(userId)
          .listen(
            (bills) {
              _bills = bills;
              markLoaded();
              refreshReminders();
              notifyListeners();
            },
            onError: (Object error) {
              markLoadFailed(error);
              notifyListeners();
            },
          ),
    );
  }

  /// Bills grouped as upcoming, overdue, paid and closed.
  Map<String, List<BillReminderModel>> getBillsByStatus() {
    final upcoming = <BillReminderModel>[];
    final overdue = <BillReminderModel>[];
    final paid = <BillReminderModel>[];
    final closed = <BillReminderModel>[];

    for (var bill in _bills) {
      if (bill.isPaid) {
        paid.add(bill);
      } else if (bill.isClosed) {
        closed.add(bill);
      } else if (bill.isOverdue) {
        overdue.add(bill);
      } else {
        upcoming.add(bill);
      }
    }

    paid.sort((a, b) {
      final dateA = a.paidDate ?? a.dueDate;
      final dateB = b.paidDate ?? b.dueDate;
      return dateB.compareTo(dateA);
    });

    closed.sort((a, b) {
      final dateA = a.closedDate ?? a.dueDate;
      final dateB = b.closedDate ?? b.dueDate;
      return dateB.compareTo(dateA);
    });

    return {
      'upcoming': upcoming,
      'overdue': overdue,
      'paid': paid,
      'closed': closed,
    };
  }

  // Clear error
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
