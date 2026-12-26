import 'package:flutter/material.dart';

import '../models/fish.dart';
import '../services/fish_api_service.dart';
import 'common_ui.dart';
import 'customer_form.dart';
import 'sales_card.dart';

/// Give fish to a customer now, to be paid later.
class CreditDialog extends StatefulWidget {
  final FishPond pond;
  final FishApiService api;

  const CreditDialog({super.key, required this.pond, required this.api});

  @override
  State<CreditDialog> createState() => _CreditDialogState();
}

class _CreditDialogState extends State<CreditDialog> {
  final TextEditingController _count = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  List<Customer>? _customers;
  Customer? _customer;
  FishStock? _stock;
  String? _error;
  bool _sending = false;
  String? _requestId;
  String? _requestKey;

  @override
  void initState() {
    super.initState();
    final active = widget.pond.active;
    if (active.isNotEmpty) _stock = active.first;
    _loadCustomers();
  }

  @override
  void dispose() {
    _count.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    try {
      final customers = await widget.api.fetchCustomers();
      if (!mounted) return;
      setState(() => _customers = customers);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = fishErrorText(e));
    }
  }

  Future<void> _newCustomer() async {
    final added = await showCustomerForm(context, widget.api);
    if (added && mounted) await _loadCustomers();
  }

  Future<void> _save() async {
    final stock = _stock;
    final customer = _customer;
    final count = int.tryParse(_count.text.trim());
    final amount = int.tryParse(_amount.text.trim());
    if (stock == null || _sending) return;
    if (customer == null) {
      setState(() => _error = 'Choose a customer.');
      return;
    }
    if (count == null || count < 1 || count > stock.count) {
      setState(() => _error = 'Enter a number from 1 to ${stock.count}.');
      return;
    }
    if (amount == null || amount < 1 || amount > 1000000000) {
      setState(() => _error = 'Enter the total amount to be paid (rupees).');
      return;
    }

    final key = '${customer.id}|${stock.species}|$count|$amount';
    if (_requestKey != key) {
      _requestKey = key;
      _requestId = FishApiService.newRequestId();
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.addCredit(
        requestId: _requestId!,
        customerId: customer.id,
        pondId: widget.pond.pondId,
        species: stock.species,
        count: count,
        amountPkr: amount,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        '${customer.name} owes ${formatPkr(amount)} for $count ${stock.species}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is FishRefused
            ? e.message
            : 'No answer from the server. Press Save again with the same values; it will not be counted twice.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final customers = _customers;
    final stock = _stock;
    return PopScope(
      canPop: !_sending,
      child: AlertDialog(
        title: Text('Credit - ${widget.pond.name}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (customers == null)
                const Text('Loading customers...')
              else
                DropdownButtonFormField<int>(
                  key: ValueKey(customers.length),
                  initialValue: _customer?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Customer'),
                  items: [
                    for (final c in customers)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          c.phone.isEmpty ? c.name : '${c.name} (${c.phone})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _sending
                      ? null
                      : (id) => setState(() {
                            _customer =
                                customers.firstWhere((c) => c.id == id);
                            _error = null;
                          }),
                ),
              TextButton.icon(
                onPressed: _sending ? null : _newCustomer,
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('New customer'),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in widget.pond.active)
                    ChoiceChip(
                      label: Text('${s.species}  ${s.count}'),
                      selected: s.id == stock?.id,
                      onSelected: _sending
                          ? null
                          : (_) => setState(() => _stock = s),
                    ),
                ],
              ),
              TextField(
                controller: _count,
                enabled: !_sending,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Number of fish'),
              ),
              TextField(
                controller: _amount,
                enabled: !_sending,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Total amount to pay later',
                  prefixText: 'Rs ',
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.red),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _sending ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _sending ? null : _save,
            child: Text(_sending ? 'Saving...' : 'Save'),
          ),
        ],
      ),
    );
  }
}
