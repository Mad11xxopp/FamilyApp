import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/food_price_entry.dart';

class FoodPriceCatalogService {
  static const _assetPath = 'assets/wfp_food_prices_kaz.csv';
  static const _capitalMarkets = {'astana', 'nur-sultan', 'nursultan'};

  List<FoodPriceEntry>? _cache;

  Future<List<FoodPriceEntry>> loadProducts() async {
    final cached = _cache;
    if (cached != null) return cached;

    final csv = await rootBundle.loadString(_assetPath);
    final rows =
        const LineSplitter()
            .convert(csv)
            .where((line) => line.trim().isNotEmpty)
            .map(_parseCsvLine)
            .toList();
    if (rows.length <= 1) return const [];

    final headers = rows.first;
    final indexes = {
      for (var i = 0; i < headers.length; i++) headers[i].trim(): i,
    };
    String value(List<String> row, String key) {
      final index = indexes[key];
      if (index == null || index >= row.length) return '';
      return row[index].trim();
    }

    final bestByCommodity = <String, FoodPriceEntry>{};
    for (final row in rows.skip(1)) {
      final price = double.tryParse(value(row, 'price'));
      final date = DateTime.tryParse(value(row, 'date'));
      final commodity = value(row, 'commodity');
      final unit = value(row, 'unit');
      final currency = value(row, 'currency');
      final priceType = value(row, 'pricetype').toLowerCase();
      if (price == null ||
          price <= 0 ||
          date == null ||
          commodity.isEmpty ||
          unit.isEmpty ||
          currency != 'KZT' ||
          priceType != 'retail') {
        continue;
      }

      final entry = FoodPriceEntry(
        category: value(row, 'category'),
        commodity: commodity,
        unit: unit,
        market: value(row, 'market'),
        currency: currency,
        price: price,
        date: date,
      );
      final key = '${commodity.toLowerCase()}|${unit.toLowerCase()}';
      final current = bestByCommodity[key];
      if (current == null || _isBetter(entry, current)) {
        bestByCommodity[key] = entry;
      }
    }

    final products = [
      ...bestByCommodity.values,
      ..._presetProducts(bestByCommodity.keys),
    ]..sort((a, b) => a.commodity.compareTo(b.commodity));
    _cache = products;
    return products;
  }

  List<FoodPriceEntry> _presetProducts(Iterable<String> existingKeys) {
    final existing = existingKeys.toSet();
    final date = DateTime(2020, 11, 15);
    final presets = [
      _preset('Bread', 'cereals and tubers', 'PCS', 180, date),
      _preset('Eggs', 'meat, fish and eggs', '10 PCS', 750, date),
      _preset('Chicken', 'meat, fish and eggs', 'KG', 1450, date),
      _preset('Rice', 'cereals and tubers', 'KG', 520, date),
      _preset('Pasta', 'cereals and tubers', 'KG', 430, date),
      _preset('Buckwheat', 'cereals and tubers', 'KG', 680, date),
      _preset('Sugar', 'miscellaneous food', 'KG', 470, date),
      _preset('Salt', 'miscellaneous food', 'KG', 120, date),
      _preset('Tea', 'miscellaneous food', 'PACK', 950, date),
      _preset('Apples', 'fruit and vegetables', 'KG', 650, date),
      _preset('Bananas', 'fruit and vegetables', 'KG', 850, date),
      _preset('Carrots', 'fruit and vegetables', 'KG', 220, date),
      _preset('Onions', 'fruit and vegetables', 'KG', 190, date),
      _preset('Tomatoes', 'fruit and vegetables', 'KG', 900, date),
      _preset('Cucumbers', 'fruit and vegetables', 'KG', 750, date),
      _preset('Cheese', 'milk and dairy', 'KG', 3200, date),
      _preset('Butter', 'milk and dairy', 'PACK', 950, date),
      _preset('Yogurt', 'milk and dairy', 'PCS', 350, date),
      _preset('Kefir', 'milk and dairy', 'L', 420, date),
      _preset('Fish', 'meat, fish and eggs', 'KG', 2300, date),
    ];
    return presets
        .where(
          (item) =>
              !existing.contains(
                '${item.commodity.toLowerCase()}|${item.unit.toLowerCase()}',
              ),
        )
        .toList();
  }

  FoodPriceEntry _preset(
    String commodity,
    String category,
    String unit,
    double price,
    DateTime date,
  ) {
    return FoodPriceEntry(
      category: category,
      commodity: commodity,
      unit: unit,
      market: 'Family preset',
      currency: 'KZT',
      price: price,
      date: date,
    );
  }

  bool _isBetter(FoodPriceEntry next, FoodPriceEntry current) {
    final nextCapital = _isCapitalMarket(next.market);
    final currentCapital = _isCapitalMarket(current.market);
    if (nextCapital != currentCapital) return nextCapital;
    return next.date.isAfter(current.date);
  }

  bool _isCapitalMarket(String market) {
    final normalized = market.toLowerCase().replaceAll(' ', '');
    return _capitalMarkets.contains(normalized);
  }

  List<String> _parseCsvLine(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    var quoted = false;

    for (var i = 0; i < line.length; i++) {
      final char = line[i];
      if (char == '"') {
        if (quoted && i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (char == ',' && !quoted) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    result.add(buffer.toString());
    return result;
  }
}
