import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class CryptoTicker extends StatefulWidget {
  const CryptoTicker({Key? key}) : super(key: key);

  @override
  _CryptoTickerState createState() => _CryptoTickerState();
}

class _CryptoTickerState extends State<CryptoTicker> {
  List<CryptoCoin> _coins = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _fetchPrices();
  }

  Future<void> _fetchPrices() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final response = await http.get(
        Uri.parse('https://api.coingecko.com/api/v3/coins/markets?vs_currency=usd&order=market_cap_desc&per_page=5&page=1&sparkline=false&price_change_percentage=24h'),
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          _coins = data.map((coin) => CryptoCoin.fromJson(coin)).toList();
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
      print('Error fetching crypto prices: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      decoration: BoxDecoration(
        color: const Color(0xFF212329),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: _isLoading
          ? const Center(
        child: SizedBox(
          height: 70,
          child: Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.amber),
            ),
          ),
        ),
      )
          : _hasError
          ? Center(
        child: TextButton.icon(
          onPressed: _fetchPrices,
          icon: const Icon(Icons.refresh, color: Colors.amber),
          label: const Text(
            'Error loading prices. Tap to retry',
            style: TextStyle(color: Colors.white),
          ),
        ),
      )
          : SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _coins.map((coin) => _buildCoinWidget(coin)).toList(),
        ),
      ),
    );
  }

  Widget _buildCoinWidget(CryptoCoin coin) {
    final bool isPositive = coin.priceChangePercentage24h >= 0;

    return Container(
      width: 140,
      margin: const EdgeInsets.symmetric(horizontal: 8.0),
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2F36),
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Image.network(
                coin.imageUrl,
                width: 24,
                height: 24,
                errorBuilder: (context, error, stackTrace) =>
                const Icon(Icons.currency_bitcoin, color: Colors.amber, size: 24),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  coin.symbol.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '\$${coin.currentPrice.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                isPositive ? Icons.arrow_upward : Icons.arrow_downward,
                color: isPositive ? Colors.green : Colors.red,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                '${isPositive ? "+" : ""}${coin.priceChangePercentage24h.toStringAsFixed(2)}%',
                style: TextStyle(
                  color: isPositive ? Colors.green : Colors.red,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class CryptoCoin {
  final String id;
  final String symbol;
  final String name;
  final String imageUrl;
  final double currentPrice;
  final double priceChangePercentage24h;

  CryptoCoin({
    required this.id,
    required this.symbol,
    required this.name,
    required this.imageUrl,
    required this.currentPrice,
    required this.priceChangePercentage24h,
  });

  factory CryptoCoin.fromJson(Map<String, dynamic> json) {
    return CryptoCoin(
      id: json['id'],
      symbol: json['symbol'],
      name: json['name'],
      imageUrl: json['image'],
      currentPrice: json['current_price'].toDouble(),
      priceChangePercentage24h: json['price_change_percentage_24h']?.toDouble() ?? 0.0,
    );
  }
}