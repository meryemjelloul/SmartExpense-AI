
import 'package:flutter/material.dart';

import '../models/expense.dart';
import 'expenses/expense_form_screen.dart';

class AddExpenseScreen extends StatelessWidget {
  final Expense? expense;

  const AddExpenseScreen({
    super.key,
    this.expense,
  });

  @override
  Widget build(BuildContext context) {
    return ExpenseFormScreen(
      expense: expense,
    );
  }
}
