import 'dart:convert';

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

  Future<List<FishSale>> fetchSales() async {
    final body = _decode(await http.get(_uri('sales')).timeout(_timeout));
    return ((body['data'] as List<dynamic>?) ?? <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(FishSale.fromJson)
        .toList();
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
  }) async {
    _decode(await http
        .post(
          _uri('sell'),
          headers: _json,
          body: jsonEncode({
            'request_id': requestId,
            'pond_id': pondId,
            'species': species,
            'count': count,
          }),
        )
        .timeout(_timeout));
  }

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
