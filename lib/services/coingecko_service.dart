import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/crypto_coin.dart';


class CoinGeckoService {
  static const String _baseUrl = 'https://api.coingecko.com/api/v3';
  
  static List<CryptoCoin>? _cachedCoins;
  static DateTime? _lastFetchTime;

  Future<List<CryptoCoin>> getTopCoins({bool forceRefresh = false}) async {
    if (!forceRefresh && 
        _cachedCoins != null && 
        _lastFetchTime != null &&
        DateTime.now().difference(_lastFetchTime!) < const Duration(minutes: 2)) {
      return _cachedCoins!;
    }

    try {
      final url = Uri.parse(
        '$_baseUrl/coins/markets?vs_currency=usd&order=market_cap_desc'
        '&per_page=50&page=1&sparkline=true&price_change_percentage=24h',
      );

      debugPrint('Fetching coins from CoinGecko...');
      
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('Request timeout - please check your internet connection');
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        
        final coins = data.map((json) => CryptoCoin.fromJson(json)).toList();
        
        _cachedCoins = coins;
        _lastFetchTime = DateTime.now();
        
        debugPrint('Successfully fetched ${coins.length} coins');
        return coins;
      } else if (response.statusCode == 429) {
        throw Exception('Too many requests. Please wait a moment and try again.');
      } else {
        throw Exception('Failed to load coins: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching coins: $e');
      
      if (_cachedCoins != null) {
        debugPrint('Using cached data');
        return _cachedCoins!;
      }
      
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getCoinDetails(String coinId) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/coins/$coinId?localization=false&tickers=false'
        '&market_data=true&community_data=false&developer_data=false&sparkline=true',
      );

      debugPrint('Fetching details for $coinId...');

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('Request timeout - please check your internet connection');
        },
      );

      if (response.statusCode == 200) {
        debugPrint('Successfully fetched details for $coinId');
        return json.decode(response.body);
      } else if (response.statusCode == 429) {
        throw Exception('Too many requests. Please wait a moment and try again.');
      } else {
        throw Exception('Failed to load coin details: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching coin details: $e');
      rethrow;
    }
  }

  Future<List<List<num>>> getCoinMarketChart(String coinId, int days) async {
    try {
      final url = Uri.parse(
        '$_baseUrl/coins/$coinId/market_chart?vs_currency=usd&days=$days',
      );

      debugPrint('Fetching market chart for $coinId ($days days)...');

      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('Request timeout - please check your internet connection');
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final prices = data['prices'] as List;
        debugPrint('Successfully fetched ${prices.length} data points');
        return prices.map((e) => (e as List).cast<num>()).toList();
      } else if (response.statusCode == 429) {
        throw Exception('Too many requests. Please wait a moment and try again.');
      } else {
        throw Exception('Failed to load market chart: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching market chart: $e');
      rethrow;
    }
  }

  Future<List<CryptoCoin>> searchCoins(String query) async {
    if (query.isEmpty) {
      return await getTopCoins();
    }

    try {
      final allCoins = await getTopCoins();
      
      final results = allCoins.where((coin) {
        final searchLower = query.toLowerCase();
        return coin.name.toLowerCase().contains(searchLower) ||
               coin.symbol.toLowerCase().contains(searchLower);
      }).toList();

      debugPrint('Found ${results.length} coins matching "$query"');
      return results;
    } catch (e) {
      debugPrint('Error searching coins: $e');
      rethrow;
    }
  }

  void clearCache() {
    _cachedCoins = null;
    _lastFetchTime = null;
    debugPrint('Cache cleared');
  }
}