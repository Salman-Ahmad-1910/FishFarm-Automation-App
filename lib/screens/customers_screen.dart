import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/fish.dart';
import '../services/fish_api_service.dart';
import '../widgets/common_ui.dart';
import '../widgets/customer_form.dart';
import '../widgets/sales_card.dart';

/// Customers and what they still owe.
class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final FishApiService _api = FishApiService();
  List<Customer>? _customers;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final customers = await _api.fetchCustomers();
      if (!mounted) return;
      setState(() {
        _customers = customers;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = fishErrorText(e));
    }
  }

  Future<void> _add() async {
    if (await showCustomerForm(context, _api) && mounted) await _load();
  }

  Future<void> _open(Customer customer) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CreditsScreen(customer: customer),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final customers = _customers;
    final owed =
        customers?.fold<int>(0, (sum, c) => sum + c.outstandingPkr) ?? 0;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Customers & Credit'),
        backgroundColor: AppColors.card,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Customer'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
            children: [
              AppCard(
                child: Text(
                  'Money still to receive: ${formatPkr(owed)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.orange,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (_error != null) ...[
                ErrorBanner(title: 'Customers', message: _error!),
                const SizedBox(height: 10),
              ],
              if (customers == null)
                const SkeletonBlock(height: 120)
              else if (customers.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No customers yet.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final c in customers)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        title: Text(c.name),
                        subtitle: c.phone.isEmpty ? null : Text(c.phone),
                        trailing: Text(
                          formatPkr(c.outstandingPkr),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: c.outstandingPkr > 0
                                ? AppColors.orange
                                : AppColors.green,
                          ),
                        ),
                        onTap: () => _open(c),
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

/// One customer's credits, with "receive payment".
class _CreditsScreen extends StatefulWidget {
  final Customer customer;

  const _CreditsScreen({required this.customer});

  @override
  State<_CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<_CreditsScreen> {
  final FishApiService _api = FishApiService();
  List<Credit>? _credits;
  Map<String, String> _pondNames = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final credits = await _api.fetchCredits(widget.customer.id);
      final ponds = await _api.fetchPonds();
      if (!mounted) return;
      setState(() {
        _credits = credits;
        _pondNames = {for (final p in ponds) p.pondId: p.name};
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = fishErrorText(e));
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pay(Credit credit) async {
    final paid = await showDialog<int>(
      context: context,
      builder: (_) => _PayDialog(api: _api, credit: credit),
    );
    if (paid != null) _message('${formatPkr(paid)} received and added to sales');
    if (mounted) await _load();
  }

  Future<void> _cancel(Credit credit) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this credit?'),
        content: Text(
          'Use this only for a wrong entry. ${credit.count} ${credit.species} '
          'will go back to the pond.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel credit'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.cancelCredit(credit.id);
      _message('Credit cancelled');
    } catch (e) {
      _message(fishErrorText(e));
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final credits = _credits;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(widget.customer.name),
        backgroundColor: AppColors.card,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              if (_error != null) ...[
                ErrorBanner(title: 'Credit', message: _error!),
                const SizedBox(height: 10),
              ],
              if (credits == null)
                const SkeletonBlock(height: 120)
              else if (credits.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'No credit yet. Use a pond\'s 3-dot menu in Stock.',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                for (final c in credits) _row(c),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(Credit c) {
    final date = c.createdAt == null
        ? ''
        : DateFormat('dd MMM yyyy').format(c.createdAt!.toLocal());
    final paid = c.remainingPkr <= 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${c.count} ${c.species} - ${_pondNames[c.pondId] ?? c.pondId}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              date,
              style: const TextStyle(fontSize: 11, color: AppColors.muted),
            ),
            const SizedBox(height: 6),
            Text(
              'Total ${formatPkr(c.amountPkr)}  ·  Paid ${formatPkr(c.paidPkr)}',
              style: const TextStyle(fontSize: 12, color: AppColors.label),
            ),
            Text(
              paid ? 'PAID' : 'To receive ${formatPkr(c.remainingPkr)}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: paid ? AppColors.green : AppColors.orange,
              ),
            ),
            if (!paid)
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: () => _pay(c),
                    child: const Text('Receive payment'),
                  ),
                  if (c.paidPkr == 0)
                    TextButton(
                      onPressed: () => _cancel(c),
                      child: const Text('Wrong entry'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _PayDialog extends StatefulWidget {
  final FishApiService api;
  final Credit credit;

  const _PayDialog({required this.api, required this.credit});

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  late final TextEditingController _amount =
      TextEditingController(text: '${widget.credit.remainingPkr}');
  String? _error;
  bool _sending = false;
  String? _requestId;
  int? _requestAmount;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = int.tryParse(_amount.text.trim());
    if (_sending) return;
    if (amount == null || amount < 1 || amount > widget.credit.remainingPkr) {
      setState(
        () => _error =
            'Enter an amount from 1 to ${widget.credit.remainingPkr}.',
      );
      return;
    }
    if (_requestAmount != amount) {
      _requestAmount = amount;
      _requestId = FishApiService.newRequestId();
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.payCredit(widget.credit.id, _requestId!, amount);
      if (mounted) Navigator.pop(context, amount);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is FishRefused
            ? e.message
            : 'No answer from the server. Press Receive again with the same amount; it will not be counted twice.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        title: const Text('Receive payment'),
        content: TextField(
          controller: _amount,
          enabled: !_sending,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Amount received',
            prefixText: 'Rs ',
            helperText: 'Full or part payment',
            errorText: _error,
            errorMaxLines: 4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _sending ? null : _save,
            child: Text(_sending ? 'Saving...' : 'Receive'),
          ),
        ],
      ),
    );
  }
}
