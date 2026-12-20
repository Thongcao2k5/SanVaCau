import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/storage/local_stage_cache.dart';

class VietnamProvince {
  const VietnamProvince({
    required this.code,
    required this.name,
    this.administrativeLevel = '',
  });

  final String code;
  final String name;
  final String administrativeLevel;

  factory VietnamProvince.fromJson(Map<String, dynamic> json) {
    return VietnamProvince(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      administrativeLevel: json['administrativeLevel']?.toString() ?? '',
    );
  }
}

class VietnamCommune {
  const VietnamCommune({
    required this.code,
    required this.name,
    required this.provinceCode,
    this.administrativeLevel = '',
  });

  final String code;
  final String name;
  final String provinceCode;
  final String administrativeLevel;

  factory VietnamCommune.fromJson(Map<String, dynamic> json) {
    return VietnamCommune(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      provinceCode: json['provinceCode']?.toString() ?? '',
      administrativeLevel: json['administrativeLevel']?.toString() ?? '',
    );
  }
}

class VietnamAddressApi {
  VietnamAddressApi({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  static const String _baseUrl = 'https://production.cas.so/address-kit/latest';
  static const String _provincesCacheKey = 'vn_provinces';
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _httpClient;

  Future<List<VietnamProvince>> getProvinces() async {
    final cached = await LocalStageCache.readMap(_provincesCacheKey);
    if (cached != null) {
      final list = _parseProvinces(cached['provinces']);
      if (list.isNotEmpty) return list;
    }

    final response = await _httpClient
        .get(Uri.parse('$_baseUrl/provinces'))
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Không thể tải danh sách Tỉnh/Thành phố');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final rawList = decoded['provinces'] as List<dynamic>? ?? const [];
    final provinces = _parseProvinces(rawList);
    if (provinces.isNotEmpty) {
      await LocalStageCache.writeMap(_provincesCacheKey, {
        'provinces': rawList,
      });
    }
    return provinces;
  }

  Future<List<VietnamCommune>> getCommunes(String provinceCode) async {
    final cacheKey = 'vn_communes_$provinceCode';
    final cached = await LocalStageCache.readMap(cacheKey);
    if (cached != null) {
      final list = _parseCommunes(cached['communes']);
      if (list.isNotEmpty) return list;
    }

    final response = await _httpClient
        .get(Uri.parse('$_baseUrl/provinces/$provinceCode/communes'))
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Không thể tải danh sách Phường/Xã');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final rawList = decoded['communes'] as List<dynamic>? ?? const [];
    final communes = _parseCommunes(rawList);
    if (communes.isNotEmpty) {
      await LocalStageCache.writeMap(cacheKey, {'communes': rawList});
    }
    return communes;
  }

  List<VietnamProvince> _parseProvinces(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(VietnamProvince.fromJson)
        .where((p) => p.code.isNotEmpty && p.name.isNotEmpty)
        .toList();
  }

  List<VietnamCommune> _parseCommunes(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(VietnamCommune.fromJson)
        .where((c) => c.code.isNotEmpty && c.name.isNotEmpty)
        .toList();
  }
}
