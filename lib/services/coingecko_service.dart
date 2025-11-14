import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/crypto_coin.dart';

class CoinGeckoService {
  static const String _baseUrl = 'https://api.coingecko.com/api/v3';
  
  static const String _cacheKeyCoins = 'cached_coins';
  static const String _cacheKeyTimestamp = 'cache_timestamp';

  Future<List<CryptoCoin>> getTopCoins({bool forceRefresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    
    if (!forceRefresh) {
      final cachedData = await _loadFromCache(prefs);
      if (cachedData != null) {
        debugPrint('Using cached data');
        return cachedData;
      }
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
        
        await _saveToCache(prefs, coins);
        
        debugPrint('Successfully fetched ${coins.length} coins');
        return coins;
      } else if (response.statusCode == 429) {
        throw Exception('Too many requests. Please wait a moment and try again.');
      } else {
        throw Exception('Failed to load coins: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Error fetching coins: $e');
      
      final cachedData = await _loadFromCache(prefs, ignoreExpiry: true);
      if (cachedData != null) {
        debugPrint('Using cached data as fallback');
        return cachedData;
      }
      
      rethrow;
    }
  }

  Future<List<CryptoCoin>?> _loadFromCache(
    SharedPreferences prefs, {
    bool ignoreExpiry = false,
  }) async {
    try {
      final cachedJson = prefs.getString(_cacheKeyCoins);
      final timestamp = prefs.getInt(_cacheKeyTimestamp);
      
      if (cachedJson == null || timestamp == null) {
        return null;
      }

      if (!ignoreExpiry) {
        final cacheTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
        final age = DateTime.now().difference(cacheTime);
        
        if (age.inMinutes > 2) {
          debugPrint('Cache expired (${age.inMinutes} minutes old)');
          return null;
        }
      }

      final List<dynamic> jsonList = json.decode(cachedJson);
      final coins = jsonList.map((json) => CryptoCoin.fromJson(json)).toList();
      
      return coins;
    } catch (e) {
      debugPrint('Error loading cache: $e');
      return null;
    }
  }

  Future<void> _saveToCache(SharedPreferences prefs, List<CryptoCoin> coins) async {
    try {
      final jsonList = coins.map((coin) => coin.toJson()).toList();
      final jsonString = json.encode(jsonList);
      
      await prefs.setString(_cacheKeyCoins, jsonString);
      await prefs.setInt(_cacheKeyTimestamp, DateTime.now().millisecondsSinceEpoch);
      
      debugPrint('Data cached successfully');
    } catch (e) {
      debugPrint('Error saving cache: $e');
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

  Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheKeyCoins);
      await prefs.remove(_cacheKeyTimestamp);
      debugPrint('Cache cleared');
    } catch (e) {
      debugPrint('Error clearing cache: $e');
    }
  }
}