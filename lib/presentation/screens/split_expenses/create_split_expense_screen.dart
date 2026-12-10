import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/split_expense_provider.dart';
import '../../../providers/expense_provider.dart';
import '../../../providers/friend_provider.dart';
import '../../../providers/group_provider.dart';
import '../../../data/models/split_expense_model.dart';
import '../../../data/models/expense_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/split_preview.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/user_message.dart';

class CreateSplitExpenseScreen extends StatefulWidget {
  const CreateSplitExpenseScreen({super.key});

  @override
  State<CreateSplitExpenseScreen> createState() =>
      _CreateSplitExpenseScreenState();
}

class _CreateSplitExpenseScreenState extends State<CreateSplitExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _splitMethod = 'equal'; // 'equal' or 'custom'
  final Set<String> _selectedFriendIds = {};
  String? _selectedGroupId;
  final Map<String, TextEditingController> _customAmountControllers = {};
  bool _isLoading = false;
  String _friendQuery = '';

  @override
  void initState() {
    super.initState();
    _amountController.addListener(_updatePreview);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final id = context.read<AuthProvider>().currentUser?.id;
      if (id == null) return;
      context.read<FriendProvider>().loadFriends(id);
      context.read<GroupProvider>().loadGroups(id);
    });
  }

  void _updatePreview() {
    if (mounted) setState(() {});
  }

  SplitPreview _preview() => SplitPreview.calculate(
    _amountController.text,
    _selectedFriendIds.toList(),
    equal: _splitMethod == 'equal',
    customAmounts: {
      for (final entry in _customAmountControllers.entries)
        entry.key: entry.value.text,
    },
  );

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    for (var controller in _customAmountControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onGroupSelected(String? groupId) {
    if (groupId == null) {
      setState(() => _selectedGroupId = null);
      return;
    }

    final groupProvider = context.read<GroupProvider>();
    final group = groupProvider.getGroupById(groupId);

    if (group != null) {
      setState(() {
        _selectedGroupId = groupId;
        _selectedFriendIds.clear();
        _selectedFriendIds.addAll(group.memberIds);
        if (_splitMethod == 'custom') {
          for (final id in _selectedFriendIds) {
            _customAmountControllers[id] ??= TextEditingController();
          }
        }
      });
    }
  }

  Future<void> _saveSplitExpense() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final preview = _preview();
    if (preview.error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(preview.error!)));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = context.read<AuthProvider>();
      final expenseProvider = context.read<ExpenseProvider>();
      final splitProvider = context.read<SplitExpenseProvider>();

      final totalAmount = double.parse(_amountController.text);
      final splits = preview.friends;
      final settled = {for (final id in splits.keys) id: false};

      final splitExpense = SplitExpenseModel(
        id: Uuid().v4(),
        expenseId: Uuid().v4(),
        creatorId: authProvider.currentUser!.id,
        totalAmount: totalAmount,
        category: 'General',
        description: _descriptionController.text.trim(),
        date: DateTime.now(),
        splits: splits,
        settled: settled,
      );

      await splitProvider.addSplitExpense(splitExpense);

      // Calculate user's share
      final userShare = preview.yourShare;

      // Create a regular expense for user's share
      if (userShare > 0) {
        final userExpense = ExpenseModel(
          id: Uuid().v4(),
          userId: authProvider.currentUser!.id,
          amount: userShare,
          category: 'General',
          description: '${_descriptionController.text.trim()} (Your share)',
          date: DateTime.now(),
          isSplit: false,
        );

        await expenseProvider.addExpense(userExpense);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Split expense created! Your share (${Money.format(userShare)}) added to expenses.',
            ),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userMessage(
                e,
                "Couldn't save the split. Check your connection and try again.",
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final friendProvider = context.watch<FriendProvider>();
    final groupProvider = context.watch<GroupProvider>();

    return Scaffold(
      appBar: AppBar(title: Text('Split Expense')),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Amount
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Total Amount',
                  prefixText: '₹ ',
                  prefixStyle: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                validator: (value) => SplitPreview.calculate(
                  value ?? '',
                  const ['friend'],
                  equal: true,
                ).error,
              ),
              SizedBox(height: 20),

              // Description
              TextFormField(
                controller: _descriptionController,
                decoration: InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.description),
                  hintText: 'Dinner, Movie, etc.',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter description';
                  }
                  return null;
                },
              ),
              SizedBox(height: 24),

              // Group Selection
              if (groupProvider.groups.isNotEmpty) ...[
                Text(
                  'Quick Select Group',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: groupProvider.groups.map((group) {
                    final isSelected = _selectedGroupId == group.id;
                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(group.emoji ?? '👥'),
                          SizedBox(width: 6),
                          Text(group.name),
                        ],
                      ),
                      selected: isSelected,
                      onSelected: (selected) {
                        _onGroupSelected(selected ? group.id : null);
                      },
                      selectedColor: AppTheme.primaryColor.withValues(
                        alpha: 0.3,
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 24),
              ],

              // Friend Selection
              Text(
                'People · ${_selectedFriendIds.length} selected',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search friends by name or email',
                ),
                onChanged: (value) =>
                    setState(() => _friendQuery = value.trim().toLowerCase()),
              ),
              const SizedBox(height: 8),

              if (friendProvider.friends.isEmpty)
                Container(
                  padding: EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'No friends available. Add friends first from Friends & Groups screen.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ...friendProvider.friends
                    .where(
                      (friend) =>
                          friend.name.toLowerCase().contains(_friendQuery) ||
                          friend.email.toLowerCase().contains(_friendQuery),
                    )
                    .map((friend) {
                      final isSelected = _selectedFriendIds.contains(friend.id);
                      return CheckboxListTile(
                        title: Text(friend.name),
                        subtitle: friend.email.isNotEmpty
                            ? Text(friend.email)
                            : null,
                        value: isSelected,
                        onChanged: (value) {
                          setState(() {
                            if (value == true) {
                              _selectedFriendIds.add(friend.id);
                              if (_splitMethod == 'custom') {
                                _customAmountControllers[friend.id] =
                                    TextEditingController();
                              }
                            } else {
                              _selectedFriendIds.remove(friend.id);
                              _selectedGroupId = null;
                              _customAmountControllers[friend.id]?.dispose();
                              _customAmountControllers.remove(friend.id);
                            }
                          });
                        },
                      );
                    }),

              SizedBox(height: 24),

              // Split Method
              Text(
                'Split Method',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12),

              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'equal',
                    label: Text('Equal'),
                    icon: Icon(Icons.pie_chart),
                  ),
                  ButtonSegment(
                    value: 'custom',
                    label: Text('Custom'),
                    icon: Icon(Icons.edit),
                  ),
                ],
                selected: {_splitMethod},
                onSelectionChanged: (Set<String> newSelection) {
                  setState(() {
                    _splitMethod = newSelection.first;
                    if (_splitMethod == 'custom') {
                      for (var friendId in _selectedFriendIds) {
                        _customAmountControllers[friendId] ??=
                            TextEditingController();
                      }
                    }
                  });
                },
              ),

              // Custom amounts
              if (_splitMethod == 'custom' &&
                  _selectedFriendIds.isNotEmpty) ...[
                SizedBox(height: 20),
                Text(
                  'Enter amounts for each friend:',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                SizedBox(height: 12),
                ...friendProvider.friends
                    .where((f) => _selectedFriendIds.contains(f.id))
                    .map((friend) {
                      return Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: TextFormField(
                          controller: _customAmountControllers[friend.id],
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: friend.name,
                            prefixText: '₹ ',
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Enter amount';
                            }
                            return null;
                          },
                          onChanged: (_) => setState(() {}),
                        ),
                      );
                    }),
                SizedBox(height: 16),
                // Show user's calculated share
                Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.person,
                            color: AppTheme.primaryColor,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Your share:',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        Money.format(_preview().yourShare),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.readableColor(
                            context,
                            AppTheme.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Split preview',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (_preview().error != null)
                        Text(
                          _preview().error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        )
                      else ...[
                        Text('You pay ${Money.format(_preview().yourShare)}'),
                        for (final friend in friendProvider.friends.where(
                          (friend) => _preview().friends.containsKey(friend.id),
                        ))
                          Text(
                            '${friend.name} owes ${Money.format(_preview().friends[friend.id]!)}',
                          ),
                      ],
                    ],
                  ),
                ),
              ),

              SizedBox(height: 32),

              // Save Button
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading || _preview().error != null
                      ? null
                      : _saveSplitExpense,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                  ),
                  child: _isLoading
                      ? CircularProgressIndicator(color: Colors.white)
                      : Text(
                          'Split Expense',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
