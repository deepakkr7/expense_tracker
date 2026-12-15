import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/bill_reminder_provider.dart';
import '../../../data/models/bill_reminder_model.dart';
import '../../../core/theme/app_theme.dart';
import 'add_bill_reminder_screen.dart';
import 'edit_bill_reminder_screen.dart';
import '../../widgets/load_error_view.dart';
import '../../../core/utils/money.dart';

class BillRemindersScreen extends StatefulWidget {
  const BillRemindersScreen({super.key});

  @override
  State<BillRemindersScreen> createState() => _BillRemindersScreenState();
}

class _BillRemindersScreenState extends State<BillRemindersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadData() {
    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.currentUser?.id;

    if (userId != null) {
      context.read<BillReminderProvider>().loadBills(userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final billProvider = context.watch<BillReminderProvider>();
    final billsByStatus = billProvider.getBillsByStatus();

    return Scaffold(
      appBar: AppBar(
        title: Text('Bill Reminders'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Due'),
                  // Red count only when something is overdue.
                  if (billsByStatus['overdue']!.isNotEmpty)
                    Container(
                      margin: EdgeInsets.only(left: 4),
                      padding: EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${billsByStatus['overdue']!.length}',
                        style: TextStyle(fontSize: 10, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            Tab(text: 'History'),
          ],
        ),
      ),
      body: billProvider.loadFailed
          ? LoadErrorView(what: 'bills', onRetry: _loadData)
          : Column(
              children: [
                // Summary Card
                _buildSummaryCard(billsByStatus),

                // Tab Views
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildDueList(
                        billsByStatus['overdue']!,
                        billsByStatus['upcoming']!,
                      ),
                      _buildHistoryList(
                        billsByStatus['paid']!,
                        billsByStatus['closed']!,
                      ),
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddBillReminderScreen()),
          );
          _loadData();
        },
        icon: Icon(Icons.add),
        label: Text('Add Bill'),
        backgroundColor: AppTheme.primaryColor,
      ),
    );
  }

  Widget _buildSummaryCard(Map<String, List<BillReminderModel>> billsByStatus) {
    final upcoming = billsByStatus['upcoming']!;
    final overdue = billsByStatus['overdue']!;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryColor, Color(0xFF5146C9)],
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStat(
                'Upcoming',
                upcoming.length.toString(),
                Money.format(BillReminderProvider.totalAmount(upcoming)),
                Colors.white,
              ),
              Container(width: 1, height: 40, color: Colors.white30),
              _buildStat(
                'Overdue',
                overdue.length.toString(),
                Money.format(BillReminderProvider.totalAmount(overdue)),
                Colors.red.shade100,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStat(String label, String count, String amount, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 12),
        ),
        SizedBox(height: 4),
        Text(
          count,
          style: TextStyle(
            color: color,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            color: color.withValues(alpha: 0.9),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  /// "Dec 13" this year, "Jan 5, 2027" otherwise.
  static String _shortDate(DateTime date) => DateFormat(
    date.year == DateTime.now().year ? 'MMM d' : 'MMM d, yyyy',
  ).format(date);

  /// Overdue first, then what is due within a week, then the rest, each
  /// soonest first.
  Widget _buildDueList(
    List<BillReminderModel> overdue,
    List<BillReminderModel> upcoming,
  ) {
    if (overdue.isEmpty && upcoming.isEmpty) {
      return _buildEmpty(
        Icons.receipt_long,
        'No bills due',
        "Add a bill to get a reminder before it's due.",
      );
    }
    int bySoonest(BillReminderModel a, BillReminderModel b) =>
        a.dueDate.compareTo(b.dueDate);
    final now = DateTime.now();
    final weekEnd = DateTime(now.year, now.month, now.day + 7);
    final sorted = [...upcoming]..sort(bySoonest);
    final thisWeek = sorted.where((b) => b.dueDate.isBefore(weekEnd)).toList();
    final later = sorted.where((b) => !b.dueDate.isBefore(weekEnd)).toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, AppTheme.fabClearance),
      children: [
        ..._section(
          'Overdue',
          [...overdue]..sort(bySoonest),
          'overdue',
          color: Colors.red,
        ),
        ..._section('Due this week', thisWeek, 'upcoming'),
        ..._section('Later', later, 'upcoming'),
      ],
    );
  }

  Widget _buildHistoryList(
    List<BillReminderModel> paid,
    List<BillReminderModel> closed,
  ) {
    if (paid.isEmpty && closed.isEmpty) {
      return _buildEmpty(
        Icons.history,
        'No paid or closed bills yet',
        'Bills you mark as paid or close appear here.',
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, AppTheme.fabClearance),
      children: [
        ..._section('Paid', paid, 'paid'),
        ..._section('Closed', closed, 'closed'),
      ],
    );
  }

  List<Widget> _section(
    String title,
    List<BillReminderModel> bills,
    String type, {
    Color? color,
  }) {
    if (bills.isEmpty) return const [];
    final scheme = Theme.of(context).colorScheme;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Text(
          '${title.toUpperCase()} · ${bills.length}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: color == null
                ? scheme.onSurfaceVariant
                : AppTheme.readableColor(context, color),
          ),
        ),
      ),
      for (final bill in bills) _buildBillCard(bill, type),
    ];
  }

  Widget _buildEmpty(IconData icon, String title, String body) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: muted),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillCard(BillReminderModel bill, String type) {
    final authProvider = context.read<AuthProvider>();
    final billProvider = context.read<BillReminderProvider>();

    final daysUntilDue = bill.dueDate.difference(DateTime.now()).inDays;
    final isOverdue = type == 'overdue';
    final isPaid = type == 'paid';
    final isClosed = type == 'closed';
    final isActive = !isPaid && !isClosed;
    final scheme = Theme.of(context).colorScheme;
    final accent = isOverdue
        ? Colors.red
        : isPaid
        ? Colors.green
        : isClosed
        ? scheme.onSurfaceVariant
        : AppTheme.primaryColor;

    return Card(
      margin: EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => EditBillReminderScreen(bill: bill),
            ),
          );
          _loadData();
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // At large text sizes the icon and amount column squeeze the
              // name into a few letters per line; stack them instead.
              if (MediaQuery.textScalerOf(context).scale(10) > 13) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.billName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4),
                    // Wraps so the status moves to its own line
                    // instead of cutting the date on narrow phones.
                    Wrap(
                      spacing: 12,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today,
                              size: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _shortDate(bill.dueDate),
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (isClosed && bill.closedDate != null)
                          Text(
                            'Closed ${_shortDate(bill.closedDate!)}',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (isActive)
                          Text(
                            isOverdue
                                ? '${-daysUntilDue} days overdue'
                                : daysUntilDue == 0
                                ? 'Due today!'
                                : 'In $daysUntilDue ${daysUntilDue == 1 ? 'day' : 'days'}',
                            style: TextStyle(
                              color: isOverdue
                                  ? Colors.red
                                  : daysUntilDue <= 3
                                  ? Colors.orange
                                  : scheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Money.format(bill.amount),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: accent,
                        ),
                      ),
                      if (bill.recurrenceType != RecurrenceType.none)
                        Container(
                          margin: EdgeInsets.only(top: 4),
                          padding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _getRecurrenceLabel(bill.recurrenceType),
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.readableColor(
                                context,
                                Colors.blue,
                              ),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ] else
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isClosed ? Icons.block : Icons.receipt,
                        color: accent,
                        size: 24,
                      ),
                    ),
                    SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.billName,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 4),
                          // Wraps so the status moves to its own line
                          // instead of cutting the date on narrow phones.
                          Wrap(
                            spacing: 12,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.calendar_today,
                                    size: 14,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                  SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      _shortDate(bill.dueDate),
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (isClosed && bill.closedDate != null)
                                Text(
                                  'Closed ${_shortDate(bill.closedDate!)}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (isActive)
                                Text(
                                  isOverdue
                                      ? '${-daysUntilDue} days overdue'
                                      : daysUntilDue == 0
                                      ? 'Due today!'
                                      : 'In $daysUntilDue ${daysUntilDue == 1 ? 'day' : 'days'}',
                                  style: TextStyle(
                                    color: isOverdue
                                        ? Colors.red
                                        : daysUntilDue <= 3
                                        ? Colors.orange
                                        : scheme.onSurfaceVariant,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Money.format(bill.amount),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: accent,
                          ),
                        ),
                        if (bill.recurrenceType != RecurrenceType.none)
                          Container(
                            margin: EdgeInsets.only(top: 4),
                            padding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _getRecurrenceLabel(bill.recurrenceType),
                              style: TextStyle(
                                fontSize: 10,
                                color: AppTheme.readableColor(
                                  context,
                                  Colors.blue,
                                ),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              if (bill.notes != null && bill.notes!.isNotEmpty) ...[
                SizedBox(height: 12),
                Text(
                  bill.notes!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
              if (isClosed) ...[
                SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: Icon(Icons.restore, size: 16),
                    label: Text('Reopen', style: TextStyle(fontSize: 13)),
                    onPressed: billProvider.isLoading
                        ? null
                        : () => _reopenBill(bill),
                  ),
                ),
              ],
              if (isActive) ...[
                SizedBox(height: 12),
                // Narrower side padding (tap height unchanged) keeps all three
                // actions on one line on small phones; they still wrap at
                // large text sizes.
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 0,
                  children: [
                    if (isOverdue)
                      TextButton.icon(
                        style: TextButton.styleFrom(padding: _actionPadding),
                        icon: Icon(Icons.snooze, size: 16),
                        label: Text(
                          'Snooze 7d',
                          style: TextStyle(fontSize: 13),
                        ),
                        onPressed: () async {
                          await billProvider.snoozeBill(bill, 7);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Bill snoozed for 7 days'),
                              ),
                            );
                          }
                        },
                      ),
                    TextButton.icon(
                      icon: Icon(Icons.block, size: 16),
                      label: Text('Close', style: TextStyle(fontSize: 13)),
                      style: TextButton.styleFrom(
                        foregroundColor: scheme.onSurfaceVariant,
                        padding: _actionPadding,
                      ),
                      onPressed: billProvider.isLoading
                          ? null
                          : () => _confirmClose(bill),
                    ),
                    TextButton.icon(
                      icon: Icon(Icons.check_circle, size: 16),
                      label: Text(
                        'Mark As Paid',
                        style: TextStyle(fontSize: 13),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.green,
                        padding: _actionPadding,
                      ),
                      onPressed: billProvider.isLoading
                          ? null
                          : () async {
                              try {
                                await billProvider.markBillAsPaid(
                                  bill,
                                  authProvider.currentUser!.id,
                                );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        bill.autoCreateExpense
                                            ? 'Bill marked as paid & expense added!'
                                            : 'Bill marked as paid!',
                                      ),
                                    ),
                                  );
                                }
                              } catch (_) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Could not record payment. Check your connection and try again.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static const _actionPadding = EdgeInsets.symmetric(horizontal: 4);

  Future<void> _confirmClose(BillReminderModel bill) async {
    final recurring = bill.recurrenceType != RecurrenceType.none;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Close ${bill.billName}?'),
        content: Text(
          'Use this for a bill you no longer pay. No payment or expense is '
          'recorded and its reminders stop'
          '${recurring ? ', including future occurrences' : ''}. '
          'You can reopen it from the Closed tab.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Close bill'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<BillReminderProvider>().closeBill(bill);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${bill.billName} closed')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not close the bill. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _reopenBill(BillReminderModel bill) async {
    try {
      await context.read<BillReminderProvider>().reopenBill(bill);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${bill.billName} reopened')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not reopen the bill. Check your connection and try again.',
            ),
          ),
        );
      }
    }
  }

  String _getRecurrenceLabel(RecurrenceType type) {
    switch (type) {
      case RecurrenceType.weekly:
        return 'Weekly';
      case RecurrenceType.monthly:
        return 'Monthly';
      case RecurrenceType.quarterly:
        return 'Quarterly';
      case RecurrenceType.yearly:
        return 'Yearly';
      case RecurrenceType.custom:
        return 'Custom';
      default:
        return '';
    }
  }
}
