import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/fish.dart';

/// The server answered and refused the request, so nothing was changed.
class FishRefused implements Exception {
  final String message;
  const FishRefused(this.message);

  @override
  String toString() => message;
}

class FishApiService {
  static const Duration _timeout = Duration(seconds: 15);
  static const Map<String, String> _json = {'Content-Type': 'application/json'};

  static Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}/api/fish/$path');

  Future<List<FishPond>> fetchPonds() async {
    final body = _decode(await http.get(_uri('ponds')).timeout(_timeout));
    return ((body['data'] as List<dynamic>?) ?? <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(FishPond.fromJson)
        .toList();
  }

  /// A new id for one sale, credit or payment. Sending the same id again
  /// never counts it twice.
  static String newRequestId() {
    final random = Random.secure();
    final tail = List.generate(
      12,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    return '${DateTime.now().microsecondsSinceEpoch}-$tail';
  }

  static String photoUrl(String pondId, int version) =>
      '${_uri('photo/$pondId')}?v=$version';

  Future<List<T>> _list<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final body = _decode(await http.get(_uri(path)).timeout(_timeout));
    return ((body['data'] as List<dynamic>?) ?? <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(fromJson)
        .toList();
  }

  Future<List<Customer>> fetchCustomers() =>
      _list('customers', Customer.fromJson);

  Future<List<Credit>> fetchCredits(int customerId) =>
      _list('credits?customer_id=$customerId', Credit.fromJson);

  Future<SalesSummary> fetchSummary() async {
    final body = _decode(await http.get(_uri('summary')).timeout(_timeout));
    return SalesSummary.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// One page (100 entries) of every sale and credit payment, newest first.
  Future<({List<MoneyEntry> entries, bool more, int totalPkr})> fetchHistory(
    int offset,
  ) async {
    final body = _decode(
      await http.get(_uri('sales-history?offset=$offset')).timeout(_timeout),
    );
    final data = body['data'] as Map<String, dynamic>;
    return (
      entries: [
        for (final e in data['entries'] as List)
          MoneyEntry.fromJson(e as Map<String, dynamic>),
      ],
      more: data['more'] == true,
      totalPkr: (data['total_pkr'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> _post(String path, Map<String, dynamic> data) async {
    _decode(await http
        .post(_uri(path), headers: _json, body: jsonEncode(data))
        .timeout(_timeout));
  }

  Future<void> addCustomer(String name, String phone) =>
      _post('customers', {'name': name, 'phone': phone});

  Future<void> addCredit({
    required String requestId,
    required int customerId,
    required String pondId,
    required String species,
    required int count,
    required int amountPkr,
  }) =>
      _post('credits', {
        'request_id': requestId,
        'customer_id': customerId,
        'pond_id': pondId,
        'species': species,
        'count': count,
        'amount_pkr': amountPkr,
      });

  Future<void> payCredit(int creditId, String requestId, int amountPkr) =>
      _post('credits/$creditId/pay', {
        'request_id': requestId,
        'amount_pkr': amountPkr,
      });

  Future<void> cancelCredit(int creditId) async {
    _decode(await http.delete(_uri('credits/$creditId')).timeout(_timeout));
  }

  Future<void> uploadPhoto(String pondId, Uint8List bytes) async {
    _decode(await http
        .put(_uri('photo/$pondId'), body: bytes)
        .timeout(const Duration(seconds: 60)));
  }

  Future<void> deletePhoto(String pondId) async {
    _decode(await http.delete(_uri('photo/$pondId')).timeout(_timeout));
  }

  Future<void> addFish(String pondId, String species, int count) async {
    _decode(await http
        .post(
          _uri('add'),
          headers: _json,
          body: jsonEncode(
            {'pond_id': pondId, 'species': species, 'count': count},
          ),
        )
        .timeout(_timeout));
  }

  Future<void> setCount(int id, int count) async {
    _decode(await http
        .put(_uri('$id'), headers: _json, body: jsonEncode({'count': count}))
        .timeout(_timeout));
  }

  Future<void> remove(int id) async {
    _decode(await http.delete(_uri('$id')).timeout(_timeout));
  }

  /// Sending the same [requestId] again never subtracts the fish twice.
  Future<void> sell({
    required String requestId,
    required String pondId,
    required String species,
    required int count,
    required int amountPkr,
  }) =>
      _post('sell', {
        'request_id': requestId,
        'pond_id': pondId,
        'species': species,
        'count': count,
        'amount_pkr': amountPkr,
      });

  Map<String, dynamic> _decode(http.Response res) {
    Object? decoded;
    try {
      decoded = jsonDecode(res.body);
    } on FormatException {
      decoded = null;
    }
    final map = decoded is Map<String, dynamic> ? decoded : null;
    if (res.statusCode < 300 && map != null && map['success'] == true) {
      return map;
    }
    final message =
        map?['message']?.toString() ?? 'Server returned ${res.statusCode}';
    if (res.statusCode >= 400 && res.statusCode < 500) {
      throw FishRefused(message);
    }
    throw Exception(message);
  }
}

/// Short text for an error from the calls above.
String fishErrorText(Object e) => e is FishRefused
    ? e.message
    : 'Could not reach the server. Check the connection and the pond number before trying again.';
