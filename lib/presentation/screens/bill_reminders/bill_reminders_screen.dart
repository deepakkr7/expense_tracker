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
    _tabController = TabController(length: 4, vsync: this);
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
          // Four tabs with count badges do not fit a phone width.
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Upcoming'),
                  if (billsByStatus['upcoming']!.isNotEmpty)
                    Container(
                      margin: EdgeInsets.only(left: 3),
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${billsByStatus['upcoming']!.length}',
                        style: TextStyle(fontSize: 10, color: Colors.white),
                      ),
                    ),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Overdue'),
                  if (billsByStatus['overdue']!.isNotEmpty)
                    Container(
                      margin: EdgeInsets.only(left: 3),
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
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
            Tab(text: 'Paid'),
            Tab(text: 'Closed'),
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
                      _buildBillsList(billsByStatus['upcoming']!, 'upcoming'),
                      _buildBillsList(billsByStatus['overdue']!, 'overdue'),
                      _buildBillsList(billsByStatus['paid']!, 'paid'),
                      _buildBillsList(billsByStatus['closed']!, 'closed'),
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

  Widget _buildBillsList(List<BillReminderModel> bills, String type) {
    if (bills.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'paid'
                  ? Icons.check_circle_outline
                  : type == 'closed'
                  ? Icons.block
                  : Icons.receipt_long,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            SizedBox(height: 16),
            Text(
              type == 'upcoming'
                  ? 'No upcoming bills'
                  : type == 'overdue'
                  ? 'No overdue bills'
                  : type == 'closed'
                  ? 'No closed bills'
                  : 'No paid bills this month',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, AppTheme.fabClearance),
      itemCount: bills.length,
      itemBuilder: (context, index) {
        final bill = bills[index];
        return _buildBillCard(bill, type);
      },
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
              Row(
                children: [
                  // Icon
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
                  // Details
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
                        Row(
                          children: [
                            Icon(
                              Icons.calendar_today,
                              size: 14,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                DateFormat('MMM dd, yyyy').format(bill.dueDate),
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isClosed && bill.closedDate != null) ...[
                              SizedBox(width: 12),
                              Flexible(
                                child: Text(
                                  'Closed ${DateFormat('MMM dd').format(bill.closedDate!)}',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            if (isActive) ...[
                              SizedBox(width: 12),
                              Flexible(
                                child: Text(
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
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Amount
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
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  children: [
                    if (isOverdue)
                      TextButton.icon(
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
