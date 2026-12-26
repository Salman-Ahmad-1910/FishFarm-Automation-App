import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models/fish.dart';
import '../services/fish_api_service.dart';
import '../widgets/common_ui.dart';
import '../widgets/credit_dialog.dart';
import '../widgets/fish_picture.dart';

/// Stock page: every pond with its fish.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key});

  @override
  State<StockScreen> createState() => StockScreenState();
}

class StockScreenState extends State<StockScreen> {
  final FishApiService _api = FishApiService();
  List<FishPond>? _ponds;
  String? _error;
  bool _loading = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Reloads the ponds, for example after a sale made from the menu.
  void refresh() => _load();

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final ponds = await _api.fetchPonds();
      if (!mounted) return;
      setState(() {
        _ponds = ponds;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = fishErrorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a change, shows the result and reloads the ponds.
  Future<void> _change(Future<void> Function() action, String done) async {
    try {
      await action();
      _message(done);
    } catch (e) {
      _message(fishErrorText(e));
    }
    if (mounted) await _load();
  }

  Future<void> _add(FishPond pond) async {
    final result = await showDialog<(String, int)>(
      context: context,
      builder: (_) => _AddFishDialog(pond: pond),
    );
    if (result == null) return;
    final (species, count) = result;
    await _change(
      () => _api.addFish(pond.pondId, species, count),
      'Added $count $species to ${pond.name}',
    );
  }

  Future<void> _credit(FishPond pond) async {
    final message = await showDialog<String>(
      context: context,
      builder: (_) => CreditDialog(pond: pond, api: _api),
    );
    if (message != null) _message(message);
    if (mounted) await _load();
  }

  Future<void> _uploadPhoto(FishPond pond) async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Fish picture for ${pond.name}'),
        children: [
          SimpleDialogOption(
            onPressed: () =>
                Navigator.pop(dialogContext, ImageSource.gallery),
            child: const Text('Choose from gallery'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, ImageSource.camera),
            child: const Text('Take a photo'),
          ),
        ],
      ),
    );
    if (source == null) return;
    try {
      // Made small on the phone, so it uploads fast.
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 75,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await _api.uploadPhoto(pond.pondId, bytes);
      _message('Picture saved for ${pond.name}');
    } catch (e) {
      _message(e is FishRefused ? e.message : 'Could not upload the picture.');
    }
    if (mounted) await _load();
  }

  Future<FishStock?> _pickStock(FishPond pond, String title) async {
    if (pond.stocks.length == 1) return pond.stocks.first;
    return showDialog<FishStock>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final s in pond.stocks)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, s),
              child: Text('${s.species}  (${s.count})'),
            ),
        ],
      ),
    );
  }

  Future<void> _correct(FishPond pond) async {
    final stock = await _pickStock(pond, 'Correct which fish?');
    if (stock == null || !mounted) return;
    final count = await showDialog<int>(
      context: context,
      builder: (_) => _CountDialog(stock: stock),
    );
    if (count == null) return;
    await _change(
      () => _api.setCount(stock.id, count),
      '${stock.species} in ${pond.name} is now $count',
    );
  }

  Future<void> _remove(FishPond pond) async {
    final stock = await _pickStock(pond, 'Remove which fish?');
    if (stock == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove fish?'),
        content: Text(
          'Remove ${stock.species} (${stock.count}) from ${pond.name}? '
          'Use this only for a wrong entry. To sell fish, use Sell Fish.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _change(
      () => _api.remove(stock.id),
      '${stock.species} removed from ${pond.name}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ponds = _ponds;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Stock'),
        backgroundColor: AppColors.card,
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ResponsiveBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                const SizedBox(height: 12),
                if (_error != null) ...[
                  ErrorBanner(title: 'Fish data', message: _error!),
                  const SizedBox(height: 12),
                ],
                if (ponds == null)
                  const SkeletonBlock(height: 240)
                else ...[
                  _wing(
                    'Western Wing',
                    ponds.where((p) => p.wing == 'western').toList(),
                  ),
                  const SizedBox(height: 16),
                  _wing(
                    'Eastern Wing',
                    ponds.where((p) => p.wing == 'eastern').toList(),
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final total = _ponds?.fold<int>(0, (sum, p) => sum + p.totalCount);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fish Ponds',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  total == null
                      ? 'Loading...'
                      : '${NumberFormat.decimalPattern().format(total)} fish in all ponds',
                  style: const TextStyle(fontSize: 12, color: AppColors.label),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded, color: AppColors.label),
          ),
        ],
      ),
    );
  }

  Widget _wing(String title, List<FishPond> ponds) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.label,
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 10.0;
            final columns =
                (constraints.maxWidth / 165).floor().clamp(2, 5).toInt();
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final p in ponds) SizedBox(width: width, child: _card(p)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _card(FishPond pond) {
    final active = pond.active;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 2, 2, 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: pond.mixed ? AppColors.orange : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: pond.isOnline ? AppColors.green : AppColors.muted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  pond.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Pond options',
                padding: EdgeInsets.zero,
                iconSize: 18,
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  if (value == 'add') _add(pond);
                  if (value == 'credit') _credit(pond);
                  if (value == 'photo') _uploadPhoto(pond);
                  if (value == 'nophoto') {
                    _change(
                      () => _api.deletePhoto(pond.pondId),
                      'Picture removed from ${pond.name}',
                    );
                  }
                  if (value == 'correct') _correct(pond);
                  if (value == 'remove') _remove(pond);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'add', child: Text('Add fish')),
                  if (pond.active.isNotEmpty)
                    const PopupMenuItem(value: 'credit', child: Text('Credit')),
                  const PopupMenuItem(
                    value: 'photo',
                    child: Text('Upload picture'),
                  ),
                  if (pond.photoVersion > 0)
                    const PopupMenuItem(
                      value: 'nophoto',
                      child: Text('Remove picture'),
                    ),
                  if (pond.stocks.isNotEmpty) ...const [
                    PopupMenuItem(
                      value: 'correct',
                      child: Text('Correct number'),
                    ),
                    PopupMenuItem(value: 'remove', child: Text('Remove fish')),
                  ],
                ],
              ),
            ],
          ),
          FishPicture(
            species: active.isEmpty ? null : active.first.species,
            pond: pond,
          ),
          const SizedBox(height: 4),
          Text(
            '${NumberFormat.decimalPattern().format(pond.totalCount)} fish',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          Text(
            pond.temperatureText,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            active.isEmpty
                ? 'Empty'
                : pond.mixed
                    ? 'MIXED: ${active.map((s) => '${s.species} ${s.count}').join(', ')}'
                    : active.first.species,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: pond.mixed ? AppColors.orange : AppColors.label,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddFishDialog extends StatefulWidget {
  final FishPond pond;

  const _AddFishDialog({required this.pond});

  @override
  State<_AddFishDialog> createState() => _AddFishDialogState();
}

class _AddFishDialogState extends State<_AddFishDialog> {
  final TextEditingController _count = TextEditingController();
  late String _species;
  String? _error;

  @override
  void initState() {
    super.initState();
    final active = widget.pond.active;
    final current = active.isEmpty ? null : active.first.species;
    _species = FishSpecies.all.contains(current)
        ? current!
        : FishSpecies.all.first;
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  void _save() {
    final count = int.tryParse(_count.text.trim());
    if (count == null || count < 1 || count > 1000000) {
      setState(() => _error = 'Enter the number of fish (1 or more).');
      return;
    }
    Navigator.pop(context, (_species, count));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add fish to ${widget.pond.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _species,
              decoration: const InputDecoration(labelText: 'Species'),
              items: [
                for (final s in FishSpecies.all)
                  DropdownMenuItem(value: s, child: Text(s)),
              ],
              onChanged: (v) => _species = v ?? _species,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _count,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Number of fish to add',
                errorText: _error,
              ),
              onSubmitted: (_) => _save(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Add')),
      ],
    );
  }
}

class _CountDialog extends StatefulWidget {
  final FishStock stock;

  const _CountDialog({required this.stock});

  @override
  State<_CountDialog> createState() => _CountDialogState();
}

class _CountDialogState extends State<_CountDialog> {
  late final TextEditingController _count =
      TextEditingController(text: '${widget.stock.count}');
  String? _error;

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  void _save() {
    final count = int.tryParse(_count.text.trim());
    if (count == null || count < 0 || count > 1000000) {
      setState(() => _error = 'Enter 0 or more.');
      return;
    }
    Navigator.pop(context, count);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Correct number of ${widget.stock.species}'),
      content: TextField(
        controller: _count,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: 'Real number in the pond',
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
