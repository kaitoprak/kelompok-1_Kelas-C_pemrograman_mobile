/// A historical exchange rate data point for chart visualization.
class HistoricalRatePoint {
  const HistoricalRatePoint({
    required this.date,
    required this.parsedDate,
    required this.rate,
  });

  final String date;
  final DateTime parsedDate;
  final double rate;

  factory HistoricalRatePoint.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['date'] ?? '').toString();
    return HistoricalRatePoint(
      date: rawDate,
      parsedDate: DateTime.tryParse(rawDate) ?? DateTime.now(),
      rate: (json['rate'] as num).toDouble(),
    );
  }
}

/// Supported chart time ranges.
enum ChartRange {
  sevenDays('7D', '7 days', 7),
  thirtyDays('30D', '30 days', 30),
  ninetyDays('90D', '90 days', 90),
  oneYear('1Y', '1 year', 365);

  const ChartRange(this.shortLabel, this.fullLabel, this.days);

  final String shortLabel;
  final String fullLabel;
  final int days;
}
