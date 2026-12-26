import 'package:flutter/material.dart';

import '../services/fish_api_service.dart';
import 'common_ui.dart';

/// Dialog to add a customer. Returns true when one was saved.
Future<bool> showCustomerForm(BuildContext context, FishApiService api) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _CustomerForm(api: api),
  );
  return saved == true;
}

class _CustomerForm extends StatefulWidget {
  final FishApiService api;

  const _CustomerForm({required this.api});

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (_sending) return;
    if (name.isEmpty) {
      setState(() => _error = 'Enter the customer name.');
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.api.addCustomer(name, _phone.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is FishRefused
            ? e.message
            : 'No answer from the server. Check the customer list before trying again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New customer'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              maxLength: 20,
              decoration:
                  const InputDecoration(labelText: 'Phone (optional)'),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: AppColors.red)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _sending ? null : _save,
          child: Text(_sending ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
