/// Species the farm can stock.
class FishSpecies {
  FishSpecies._();

  static const List<String> all = [
    'Catfish',
    'Tilapia',
    'Rohu',
    'Catla',
    'Mrigal',
    'Common Carp',
    'Grass Carp',
    'Silver Carp',
    'Other',
  ];

  /// Photo for a species, e.g. assets/fish/common_carp.png.
  static String assetFor(String species) =>
      'assets/fish/${species.toLowerCase().replaceAll(' ', '_')}.png';
}

class FishStock {
  final int id;
  final String species;
  final int count;

  const FishStock({
    required this.id,
    required this.species,
    required this.count,
  });

  factory FishStock.fromJson(Map<String, dynamic> j) => FishStock(
        id: (j['id'] as num).toInt(),
        species: (j['species'] ?? '').toString(),
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class FishPond {
  final String pondId;
  final String name;
  final String wing;
  final double? temperatureC;
  final bool isOnline;
  final int totalCount;
  final List<FishStock> stocks;

  const FishPond({
    required this.pondId,
    required this.name,
    required this.wing,
    required this.temperatureC,
    required this.isOnline,
    required this.totalCount,
    required this.stocks,
  });

  /// Species that still have fish in the pond.
  List<FishStock> get active => stocks.where((s) => s.count > 0).toList();

  bool get mixed => active.length > 1;

  String get temperatureText => temperatureC == null
      ? '-- °C'
      : '${temperatureC!.toStringAsFixed(1)} °C';

  factory FishPond.fromJson(Map<String, dynamic> j) => FishPond(
        pondId: (j['pond_id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        wing: (j['wing'] ?? '').toString(),
        temperatureC: (j['temperature_c'] as num?)?.toDouble(),
        isOnline: j['is_online'] == true,
        totalCount: (j['total_count'] as num?)?.toInt() ?? 0,
        stocks: ((j['stocks'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(FishStock.fromJson)
            .toList(),
      );
}

class FishSale {
  final String pondId;
  final String species;
  final int count;
  final DateTime? soldAt;

  const FishSale({
    required this.pondId,
    required this.species,
    required this.count,
    required this.soldAt,
  });

  factory FishSale.fromJson(Map<String, dynamic> j) => FishSale(
        pondId: (j['pond_id'] ?? '').toString(),
        species: (j['species'] ?? '').toString(),
        count: (j['count'] as num?)?.toInt() ?? 0,
        soldAt: DateTime.tryParse((j['created_at'] ?? '').toString()),
      );
}
