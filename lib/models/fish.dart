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

  /// Changes when the pond's picture changes; 0 means no picture.
  final int photoVersion;

  const FishPond({
    required this.pondId,
    required this.name,
    required this.wing,
    required this.temperatureC,
    required this.isOnline,
    required this.totalCount,
    required this.stocks,
    required this.photoVersion,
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
        photoVersion: (j['photo_version'] as num?)?.toInt() ?? 0,
        totalCount: (j['total_count'] as num?)?.toInt() ?? 0,
        stocks: ((j['stocks'] as List<dynamic>?) ?? <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(FishStock.fromJson)
            .toList(),
      );
}

class Customer {
  final int id;
  final String name;
  final String phone;
  final int outstandingPkr;

  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.outstandingPkr,
  });

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        id: (j['id'] as num).toInt(),
        name: (j['name'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        outstandingPkr: (j['outstanding_pkr'] as num?)?.toInt() ?? 0,
      );
}

/// Fish given to a customer to be paid later.
class Credit {
  final int id;
  final String pondId;
  final String species;
  final int count;
  final int amountPkr;
  final int paidPkr;
  final DateTime? createdAt;

  const Credit({
    required this.id,
    required this.pondId,
    required this.species,
    required this.count,
    required this.amountPkr,
    required this.paidPkr,
    required this.createdAt,
  });

  int get remainingPkr => amountPkr - paidPkr;

  factory Credit.fromJson(Map<String, dynamic> j) => Credit(
        id: (j['id'] as num).toInt(),
        pondId: (j['pond_id'] ?? '').toString(),
        species: (j['species'] ?? '').toString(),
        count: (j['count'] as num?)?.toInt() ?? 0,
        amountPkr: (j['amount_pkr'] as num?)?.toInt() ?? 0,
        paidPkr: (j['paid_pkr'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse((j['created_at'] ?? '').toString()),
      );
}

/// Money received: a cash sale or a payment of a credit.
class MoneyEntry {
  final bool isPayment;
  final String pondId;
  final String species;
  final int fish;
  final String customer;
  final int amountPkr;
  final DateTime? at;

  const MoneyEntry({
    required this.isPayment,
    required this.pondId,
    required this.species,
    required this.fish,
    required this.customer,
    required this.amountPkr,
    required this.at,
  });

  factory MoneyEntry.fromJson(Map<String, dynamic> j) => MoneyEntry(
        isPayment: j['kind'] == 'payment',
        pondId: (j['pond_id'] ?? '').toString(),
        species: (j['species'] ?? '').toString(),
        fish: (j['fish'] as num?)?.toInt() ?? 0,
        customer: (j['customer'] ?? '').toString(),
        amountPkr: (j['amount_pkr'] as num?)?.toInt() ?? 0,
        at: DateTime.tryParse((j['created_at'] ?? '').toString()),
      );
}

class SalesRange {
  final int salesPkr;
  final int count;
  final int previousPkr;

  const SalesRange({
    this.salesPkr = 0,
    this.count = 0,
    this.previousPkr = 0,
  });

  factory SalesRange.fromJson(Map<String, dynamic> j) => SalesRange(
        salesPkr: (j['sales_pkr'] as num?)?.toInt() ?? 0,
        count: (j['count'] as num?)?.toInt() ?? 0,
        previousPkr: (j['previous_pkr'] as num?)?.toInt() ?? 0,
      );
}

class SalesSummary {
  /// Keys: daily, weekly, monthly, yearly.
  final Map<String, SalesRange> ranges;
  final int totalPkr;
  final int outstandingPkr;
  final List<MoneyEntry> recent;

  const SalesSummary({
    required this.ranges,
    required this.totalPkr,
    required this.outstandingPkr,
    required this.recent,
  });

  factory SalesSummary.fromJson(Map<String, dynamic> j) {
    final ranges = (j['ranges'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    return SalesSummary(
      ranges: {
        for (final e in ranges.entries)
          e.key: SalesRange.fromJson(e.value as Map<String, dynamic>),
      },
      totalPkr: (j['total_pkr'] as num?)?.toInt() ?? 0,
      outstandingPkr: (j['outstanding_pkr'] as num?)?.toInt() ?? 0,
      recent: ((j['recent'] as List<dynamic>?) ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(MoneyEntry.fromJson)
          .toList(),
    );
  }
}
