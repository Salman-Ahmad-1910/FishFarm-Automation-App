import 'package:flutter/material.dart';

import '../models/fish.dart';
import '../services/farm_time.dart';
import '../services/fish_api_service.dart';
import '../widgets/common_ui.dart';
import '../widgets/sales_card.dart';

/// Sales history: every cash sale and credit payment with date and time.
class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final FishApiService _api = FishApiService();
  final List<MoneyEntry> _entries = [];
  int _total = 0;
  bool _more = false;
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(fromStart: true);
  }

  Future<void> _load({required bool fromStart}) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final page = await _api.fetchHistory(fromStart ? 0 : _entries.length);
      if (!mounted) return;
      setState(() {
        if (fromStart) _entries.clear();
        _entries.addAll(page.entries);
        _more = page.more;
        _total = page.totalPkr;
        _loaded = true;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = fishErrorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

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
        title: const Text('Sales History'),
        backgroundColor: AppColors.card,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _load(fromStart: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(14),
            children: [
              if (_loaded) ...[
                AppCard(
                  child: Text(
                    'Total sales: ${formatPkr(_total)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '$_error\nPull down to try again.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.red),
                  ),
                ),
              if (_loaded && _entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('No sales yet.', textAlign: TextAlign.center),
                ),
              for (final e in _entries) _row(e),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_more)
                TextButton(
                  onPressed: () => _load(fromStart: false),
                  child: const Text('Show older sales'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(MoneyEntry e) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        e.isPayment
            ? 'Credit paid by ${e.customer}'
            : '${e.fish} ${e.species} - ${_pondName(e.pondId)}',
      ),
      subtitle: Text(e.at == null ? '' : FarmTime.dateTime(e.at!)),
      trailing: Text(
        // Sales made before amounts were recorded have none.
        e.amountPkr > 0 ? formatPkr(e.amountPkr) : 'No amount',
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: AppColors.green,
        ),
      ),
    );
  }
}
