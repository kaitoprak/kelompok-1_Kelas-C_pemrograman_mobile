/// Represents a user-saved favorite currency pair (e.g. USD / IDR).
class FavoritePairModel {
  const FavoritePairModel({
    required this.base,
    required this.quote,
    required this.createdAt,
  });

  final String base;
  final String quote;
  final DateTime createdAt;

  String get id => '${base}_$quote';

  String get label => '$base / $quote';

  factory FavoritePairModel.fromJson(Map<String, dynamic> json) {
    return FavoritePairModel(
      base: (json['base'] ?? '').toString().toUpperCase(),
      quote: (json['quote'] ?? '').toString().toUpperCase(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'base': base,
        'quote': quote,
        'createdAt': createdAt.toIso8601String(),
      };
}
