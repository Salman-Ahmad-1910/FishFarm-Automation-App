import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/fish.dart';
import '../widgets/common_ui.dart';
import '../widgets/sales_card.dart';

/// The latest money received: cash sales and credit payments.
class SalesScreen extends StatelessWidget {
  final SalesSummary summary;

  const SalesScreen({super.key, required this.summary});

  static String _pondName(String id) {
    final n = int.tryParse(id.split('_').last);
    if (n == null) return id;
    String two(int v) => v.toString().padLeft(2, '0');
    return n <= 8 ? 'Western Pond ${two(n)}' : 'Eastern Pond ${two(n - 8)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Sales'),
        backgroundColor: AppColors.card,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            AppCard(
              child: Text(
                'Total sales: ${formatPkr(summary.totalPkr)}\n'
                'Still to receive on credit: '
                '${formatPkr(summary.outstandingPkr)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            if (summary.recent.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('No sales yet.', textAlign: TextAlign.center),
              ),
            for (final e in summary.recent) _row(e),
          ],
        ),
      ),
    );
  }

  Widget _row(MoneyEntry e) {
    final date = e.at == null
        ? ''
        : DateFormat('dd MMM yyyy, HH:mm').format(e.at!.toLocal());
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        e.isPayment
            ? 'Credit paid by ${e.customer}'
            : '${e.fish} ${e.species} - ${_pondName(e.pondId)}',
      ),
      subtitle: Text(date),
      trailing: Text(
        formatPkr(e.amountPkr),
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.green,
        ),
      ),
    );
  }
}
