import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/fish.dart';
import '../services/fish_api_service.dart';
import '../widgets/common_ui.dart';
import '../widgets/fish_picture.dart';

/// Search a pond, see its details and sell fish by number.
class SellFishScreen extends StatefulWidget {
  const SellFishScreen({super.key});

  @override
  State<SellFishScreen> createState() => _SellFishScreenState();
}

class _SellFishScreenState extends State<SellFishScreen> {
  final FishApiService _api = FishApiService();
  List<FishPond>? _ponds;
  List<FishSale> _sales = const [];
  String _query = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ponds = await _api.fetchPonds();
      final sales = await _api.fetchSales();
      if (!mounted) return;
      setState(() {
        _ponds = ponds;
        _sales = sales;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = fishErrorText(e));
    }
  }

  bool _matches(FishPond p) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return p.name.toLowerCase().contains(q) ||
        p.active.any((s) => s.species.toLowerCase().contains(q));
  }

  String _pondName(String id) {
    for (final p in _ponds ?? const <FishPond>[]) {
      if (p.pondId == id) return p.name;
    }
    return id;
  }

  Future<void> _open(FishPond pond) async {
    FocusScope.of(context).unfocus();
    final message = await showDialog<String>(
      context: context,
      builder: (_) => _SellDialog(pond: pond, api: _api),
    );
    if (!mounted) return;
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final ponds = _ponds;
    final matches = ponds?.where(_matches).toList() ?? const <FishPond>[];
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Sell Fish'),
        backgroundColor: AppColors.card,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ResponsiveBody(
              maxWidth: 700,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: 'Search pond or fish, e.g. Eastern 03',
                      filled: true,
                      fillColor: AppColors.card,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_error != null) ...[
                    ErrorBanner(title: 'Fish data', message: _error!),
                    const SizedBox(height: 10),
                  ],
                  if (ponds == null)
                    const SkeletonBlock(height: 160)
                  else if (matches.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No pond found', textAlign: TextAlign.center),
                    )
                  else
                    for (final p in matches) _row(p),
                  if (_sales.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Recent sales',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.label,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final s in _sales)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${s.count} ${s.species} from ${_pondName(s.pondId)}',
                        ),
                        subtitle: s.soldAt == null
                            ? null
                            : Text(
                                DateFormat('dd MMM yyyy, HH:mm')
                                    .format(s.soldAt!.toLocal()),
                              ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(FishPond p) {
    final active = p.active;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          leading: FishPicture(
            species: active.isEmpty ? null : active.first.species,
            size: 42,
          ),
          title: Text(p.name),
          subtitle: Text(
            active.isEmpty
                ? 'Empty'
                : active.map((s) => '${s.species} ${s.count}').join(', '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(
            '${p.totalCount}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          onTap: () => _open(p),
        ),
      ),
    );
  }
}

/// The pond window: full information and the number to sell.
class _SellDialog extends StatefulWidget {
  final FishPond pond;
  final FishApiService api;

  const _SellDialog({required this.pond, required this.api});

  @override
  State<_SellDialog> createState() => _SellDialogState();
}

class _SellDialogState extends State<_SellDialog> {
  final TextEditingController _count = TextEditingController();
  FishStock? _stock;
  String? _error;
  bool _sending = false;

  // The same sale sent again keeps the same id, so it is counted once.
  String? _requestId;
  String? _requestKey;

  @override
  void initState() {
    super.initState();
    final active = widget.pond.active;
    if (active.isNotEmpty) _stock = active.first;
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  int? get _number => int.tryParse(_count.text.trim());

  String _newId() {
    final random = Random.secure();
    final tail = List.generate(
      12,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    return '${DateTime.now().microsecondsSinceEpoch}-$tail';
  }

  Future<void> _sell() async {
    final stock = _stock;
    final number = _number;
    if (stock == null || _sending) return;
    if (number == null || number < 1) {
      setState(() => _error = 'Enter the number of fish sold.');
      return;
    }
    if (number > stock.count) {
      setState(() => _error = 'Only ${stock.count} ${stock.species} here.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm sale'),
        content: Text(
          'Sell $number ${stock.species} from ${widget.pond.name}?\n'
          'Fish left: ${stock.count - number}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sell'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final key = '${stock.species}|$number';
    if (_requestKey != key) {
      _requestKey = key;
      _requestId = _newId();
    }

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.sell(
        requestId: _requestId!,
        pondId: widget.pond.pondId,
        species: stock.species,
        count: number,
      );
      if (!mounted) return;
      Navigator.pop(
        context,
        'Sold $number ${stock.species} from ${widget.pond.name}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is FishRefused
            ? e.message
            : 'No answer from the server. Press Sell again with the same number; it will not be counted twice.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pond = widget.pond;
    final active = pond.active;
    final stock = _stock;
    final number = _number;
    final left = stock == null || number == null || number > stock.count
        ? null
        : stock.count - number;

    return PopScope(
      canPop: !_sending,
      child: Dialog(
        backgroundColor: AppColors.card,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: FishPicture(species: stock?.species, size: 110),
                ),
                const SizedBox(height: 8),
                Text(
                  pond.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),
                SummaryTiles(
                  tiles: [
                    SummaryTileData(
                      'Total fish',
                      '${pond.totalCount}',
                      AppColors.green,
                    ),
                    SummaryTileData(
                      'Temperature',
                      pond.temperatureText,
                      AppColors.blue,
                    ),
                    SummaryTileData(
                      'Sensor',
                      pond.isOnline ? 'Online' : 'Offline',
                      pond.isOnline ? AppColors.green : AppColors.muted,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (stock == null)
                  const Text(
                    'This pond has no fish to sell.',
                    textAlign: TextAlign.center,
                  )
                else ...[
                  if (pond.mixed)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Mixed pond: choose the fish',
                        style: TextStyle(color: AppColors.orange),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in active)
                        ChoiceChip(
                          label: Text('${s.species}  ${s.count}'),
                          selected: s.id == stock.id,
                          onSelected: _sending
                              ? null
                              : (_) => setState(() {
                                    _stock = s;
                                    _error = null;
                                  }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _count,
                    enabled: !_sending,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() => _error = null),
                    decoration: InputDecoration(
                      labelText: 'Number of fish sold',
                      border: const OutlineInputBorder(),
                      helperText:
                          left == null ? null : 'Fish left after sale: $left',
                    ),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.red),
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            _sending ? null : () => Navigator.pop(context),
                        child: const Text('Close'),
                      ),
                    ),
                    if (stock != null) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: _sending ? null : _sell,
                          child: Text(_sending ? 'Saving...' : 'Sell'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
