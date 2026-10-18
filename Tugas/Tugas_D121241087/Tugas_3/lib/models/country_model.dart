class CountryModel {
  const CountryModel({
    required this.name,
    required this.code,
    required this.region,
    required this.flagUrl,
    this.capital,
    this.population,
    this.populationYear,
    this.area,
    this.areaYear,
  });

  final String name;
  final String code;
  final String region;
  final String flagUrl;
  final String? capital;
  final int? population;
  final int? populationYear;
  final double? area;
  final int? areaYear;

  factory CountryModel.fromJson(Map<String, dynamic> json) {
    final regionJson = json['region'];
    final regionMap = regionJson is Map<String, dynamic> ? regionJson : null;

    final name = _stringValue(json['name']);
    final code = _stringValue(json['iso2Code']).toUpperCase();
    final region = _stringValue(regionMap?['value']);
    final capital = _stringValue(json['capitalCity']);

    if (name.isEmpty || code.length != 2 || region.isEmpty) {
      throw const FormatException(
          'Data negara tidak memiliki identitas lengkap.');
    }

    return CountryModel(
      name: name,
      code: code,
      region: region,
      capital: capital.isEmpty ? null : capital,
      flagUrl: 'https://flagcdn.com/w320/${code.toLowerCase()}.png',
    );
  }

  factory CountryModel.fromStorageJson(Map<String, dynamic> json) {
    final name = _stringValue(json['name']);
    final code = _stringValue(json['code']).toUpperCase();
    final region = _stringValue(json['region']);
    final flagUrl = _stringValue(json['flagUrl']);

    if (name.isEmpty || code.length != 2 || region.isEmpty || flagUrl.isEmpty) {
      throw const FormatException(
          'Data cache negara tidak memiliki identitas lengkap.');
    }

    final capital = _stringValue(json['capital']);
    return CountryModel(
      name: name,
      code: code,
      region: region,
      flagUrl: flagUrl,
      capital: capital.isEmpty ? null : capital,
      population: _intValue(json['population']),
      populationYear: _intValue(json['populationYear']),
      area: _doubleValue(json['area']),
      areaYear: _intValue(json['areaYear']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'code': code,
      'region': region,
      'flagUrl': flagUrl,
      'capital': capital,
      'population': population,
      'populationYear': populationYear,
      'area': area,
      'areaYear': areaYear,
    };
  }

  CountryModel copyWith({
    String? name,
    String? code,
    String? region,
    String? flagUrl,
    String? capital,
    int? population,
    int? populationYear,
    double? area,
    int? areaYear,
  }) {
    return CountryModel(
      name: name ?? this.name,
      code: code ?? this.code,
      region: region ?? this.region,
      flagUrl: flagUrl ?? this.flagUrl,
      capital: capital ?? this.capital,
      population: population ?? this.population,
      populationYear: populationYear ?? this.populationYear,
      area: area ?? this.area,
      areaYear: areaYear ?? this.areaYear,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CountryModel &&
        other.name == name &&
        other.code == code &&
        other.region == region &&
        other.flagUrl == flagUrl &&
        other.capital == capital &&
        other.population == population &&
        other.populationYear == populationYear &&
        other.area == area &&
        other.areaYear == areaYear;
  }

  @override
  int get hashCode => Object.hash(
        name,
        code,
        region,
        flagUrl,
        capital,
        population,
        populationYear,
        area,
        areaYear,
      );

  static String _stringValue(Object? value) {
    return value is String ? value.trim() : '';
  }

  static int? _intValue(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    return null;
  }

  static double? _doubleValue(Object? value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    return null;
  }
}
