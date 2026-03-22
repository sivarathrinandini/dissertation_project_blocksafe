import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

// Create a model for Price
class Price {
  final String symbol;
  final double price;
  final double change24h;

  Price({
    required this.symbol,
    required this.price,
    required this.change24h,
  });

  factory Price.fromJson(Map<String, dynamic> json, String symbol) {
    try {
      final price = json['chart']['result'][0]['meta']['regularMarketPrice'] as double;
      final change24h = json['chart']['result'][0]['meta']['regularMarketChangePercent'] as double;
      return Price(
        symbol: symbol,
        price: price,
        change24h: change24h,
      );
    } catch (e) {
      print('Error parsing data: $e');
      throw Exception('Error parsing data');
    }
  }
}

class MarketProvider with ChangeNotifier {
  List<Price> _prices = [];

  List<Price> get prices => _prices;

  // Function to fetch data from Yahoo Finance or an alternative API
  Future<void> fetchPrices() async {
    final bitcoinUrl = 'https://query1.finance.yahoo.com/v8/finance/chart/BTC-USD'; // Yahoo Finance URL for Bitcoin
    final stockUrl = 'https://query1.finance.yahoo.com/v8/finance/chart/AAPL'; // Yahoo Finance URL for stock (Apple)

    try {
      final response = await http.get(Uri.parse(bitcoinUrl));
      if (response.statusCode == 200) {
        final Map<String, dynamic> data = json.decode(response.body);
        final bitcoinPrice = Price.fromJson(data, 'BTC-USD');
        print('Bitcoin price fetched: \$${bitcoinPrice.price}');

        // Fetch stock data as well
        final stockResponse = await http.get(Uri.parse(stockUrl));
        if (stockResponse.statusCode == 200) {
          final Map<String, dynamic> stockData = json.decode(stockResponse.body);
          final stockPrice = Price.fromJson(stockData, 'AAPL');
          print('Stock price fetched: \$${stockPrice.price}');

          _prices = [bitcoinPrice, stockPrice]; // Add both Bitcoin and stock data to the list
          notifyListeners(); // Notify listeners when data is updated
        } else {
          print('Failed to fetch stock data');
        }
      } else {
        print('Failed to fetch Bitcoin data');
      }
    } catch (e) {
      print('Error fetching data: $e');
      throw Exception('Error fetching data');
    }
  }

  // Function to refresh the prices
  Future<void> refreshPrices() async {
    await fetchPrices();
  }
}
