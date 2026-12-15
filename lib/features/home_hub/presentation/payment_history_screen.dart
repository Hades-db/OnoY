import 'package:flutter/material.dart';

import '../../../shared/models/bill.dart';
import 'widgets/payment_tile.dart';

class PaymentHistoryScreen extends StatelessWidget {
  const PaymentHistoryScreen({super.key, required this.payments});

  final List<Bill> payments;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('История платежей')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        itemCount: payments.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, index) => PaymentTile(payment: payments[index]),
      ),
    );
  }
}
