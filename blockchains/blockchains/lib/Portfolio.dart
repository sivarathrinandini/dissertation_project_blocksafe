import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class PortfolioTrackerPage extends StatefulWidget {
  @override
  _PortfolioTrackerPageState createState() => _PortfolioTrackerPageState();
}

class _PortfolioTrackerPageState extends State<PortfolioTrackerPage> with SingleTickerProviderStateMixin {
  // Portfolio data
  List<CryptoAsset> _portfolio = [];
  Map<String, dynamic> _cryptoData = {};
  bool _isLoading = true;
  double _totalPortfolioValue = 0;
  double _totalProfitLoss = 0;
  double _percentageChange = 0;

  // Tab controller
  late TabController _tabController;

  // Charts data
  List<FlSpot> _portfolioValueData = [];
  List<PieChartSectionData> _assetAllocationData = [];

  // For price alerts
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  List<PriceAlert> _priceAlerts = [];
  Timer? _alertCheckTimer;

  // CoinGecko API URL
  final String coinGeckoUrl = 'https://api.coingecko.com/api/v3/coins/markets';
  final String coinGeckoHistoryUrl = 'https://api.coingecko.com/api/v3/coins';

  // For add asset dialog
  final TextEditingController _assetNameController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _purchasePriceController = TextEditingController();
  final TextEditingController _purchaseDateController = TextEditingController();
  final TextEditingController _alertPriceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _initializeNotifications();
    _loadPortfolio();
    _fetchCryptoData();

    // Set up alert checking timer
    _alertCheckTimer = Timer.periodic(Duration(minutes: 5), (timer) {
      _checkPriceAlerts();
    });
  }

  // Initialize notifications
  Future<void> _initializeNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    final DarwinInitializationSettings initializationSettingsIOS =
    DarwinInitializationSettings();

    final InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsIOS);

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
    );
  }

  // Load portfolio from SharedPreferences
  Future<void> _loadPortfolio() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final portfolioJson = prefs.getString('crypto_portfolio');
      final alertsJson = prefs.getString('price_alerts');

      if (portfolioJson != null) {
        List<dynamic> decoded = jsonDecode(portfolioJson);
        _portfolio = decoded.map((item) => CryptoAsset.fromJson(item)).toList();
      }

      if (alertsJson != null) {
        List<dynamic> decoded = jsonDecode(alertsJson);
        _priceAlerts = decoded.map((item) => PriceAlert.fromJson(item)).toList();
      }

    } catch (e) {
      print('Error loading portfolio: $e');
    }
  }

  // Save portfolio to SharedPreferences
  Future<void> _savePortfolio() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final portfolioJson = jsonEncode(_portfolio.map((asset) => asset.toJson()).toList());
      await prefs.setString('crypto_portfolio', portfolioJson);
    } catch (e) {
      print('Error saving portfolio: $e');
    }
  }

  // Save price alerts to SharedPreferences
  Future<void> _savePriceAlerts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final alertsJson = jsonEncode(_priceAlerts.map((alert) => alert.toJson()).toList());
      await prefs.setString('price_alerts', alertsJson);
    } catch (e) {
      print('Error saving price alerts: $e');
    }
  }

  // Fetch current crypto data
  Future<void> _fetchCryptoData() async {
    if (_portfolio.isEmpty) {
      setState(() {
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Get IDs of assets in portfolio
      final List<String> assetIds = _portfolio.map((asset) => asset.id).toSet().toList();

      if (assetIds.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Get current prices
      final response = await http.get(
          Uri.parse('$coinGeckoUrl?vs_currency=usd&ids=${assetIds.join(",")}&order=market_cap_desc&sparkline=true&price_change_percentage=24h,7d,30d')
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);

        // Format the data
        Map<String, dynamic> formattedData = {};
        for (var crypto in data) {
          formattedData[crypto['id']] = {
            'symbol': crypto['symbol'].toUpperCase(),
            'name': crypto['name'],
            'price': crypto['current_price'],
            'change24h': crypto['price_change_percentage_24h'],
            'change7d': crypto['price_change_percentage_7d_in_currency'],
            'change30d': crypto['price_change_percentage_30d_in_currency'],
            'marketCap': crypto['market_cap'],
            'image': crypto['image'],
            'sparkline': crypto['sparkline_in_7d']['price']
          };
        }

        setState(() {
          _cryptoData = formattedData;
          _calculatePortfolioMetrics();
          _generatePortfolioChartData();
          _isLoading = false;
        });

        // Check for price alerts
        _checkPriceAlerts();

      } else {
        print('Failed to load crypto data: ${response.statusCode}');
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error fetching crypto data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Calculate total portfolio value and other metrics
  void _calculatePortfolioMetrics() {
    double totalValue = 0;
    double totalCost = 0;

    for (var asset in _portfolio) {
      if (_cryptoData.containsKey(asset.id)) {
        // Current value
        double currentPrice = _cryptoData[asset.id]['price'];
        double assetValue = asset.quantity * currentPrice;
        totalValue += assetValue;

        // Original cost
        double assetCost = asset.quantity * asset.purchasePrice;
        totalCost += assetCost;
      }
    }

    _totalPortfolioValue = totalValue;
    _totalProfitLoss = totalValue - totalCost;

    if (totalCost > 0) {
      _percentageChange = (_totalProfitLoss / totalCost) * 100;
    } else {
      _percentageChange = 0;
    }
  }

  // Generate chart data for portfolio visualization
  void _generatePortfolioChartData() {
    // Generate value allocation chart data (pie chart)
    _assetAllocationData = [];

    if (_totalPortfolioValue > 0) {
      List<Color> colors = [
        Colors.blue,
        Colors.red,
        Colors.green,
        Colors.orange,
        Colors.purple,
        Colors.teal,
        Colors.amber,
        Colors.indigo,
        Colors.pink,
        Colors.lime,
      ];

      int colorIndex = 0;
      for (var asset in _portfolio) {
        if (_cryptoData.containsKey(asset.id)) {
          double currentPrice = _cryptoData[asset.id]['price'];
          double assetValue = asset.quantity * currentPrice;
          double percentage = (assetValue / _totalPortfolioValue) * 100;

          if (percentage > 0.5) { // Only show segments larger than 0.5%
            _assetAllocationData.add(
              PieChartSectionData(
                value: assetValue,
                title: '${percentage.toStringAsFixed(1)}%',
                radius: 100,
                color: colors[colorIndex % colors.length],
                titleStyle: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            );
            colorIndex++;
          }
        }
      }
    }

    // Here we would normally fetch historical portfolio value data and create line chart
    // For this example, we'll generate some mock data
    _portfolioValueData = [];
    double value = _totalPortfolioValue * 0.9; // Start at 90% of current value
    for (int i = 30; i >= 0; i--) {
      // Simple random-ish fluctuation for demo purposes
      value = value * (1 + (0.01 * (i % 3 == 0 ? 1 : -1)));
      _portfolioValueData.add(FlSpot(i.toDouble(), value));
    }
    // Add current value
    _portfolioValueData.add(FlSpot(31, _totalPortfolioValue));
  }

  // Check if any price alerts should be triggered
  void _checkPriceAlerts() {
    if (_priceAlerts.isEmpty || _cryptoData.isEmpty) return;

    List<PriceAlert> triggeredAlerts = [];

    for (var alert in _priceAlerts) {
      if (_cryptoData.containsKey(alert.assetId)) {
        double currentPrice = _cryptoData[alert.assetId]['price'];

        bool triggered = false;
        if (alert.type == AlertType.above && currentPrice >= alert.targetPrice) {
          triggered = true;
        } else if (alert.type == AlertType.below && currentPrice <= alert.targetPrice) {
          triggered = true;
        }

        if (triggered) {
          _showAlertNotification(alert, currentPrice);
          triggeredAlerts.add(alert);
        }
      }
    }

    // Remove triggered alerts
    if (triggeredAlerts.isNotEmpty) {
      setState(() {
        _priceAlerts.removeWhere((alert) => triggeredAlerts.contains(alert));
      });
      _savePriceAlerts();
    }
  }

  // Show notification for triggered price alert
  Future<void> _showAlertNotification(PriceAlert alert, double currentPrice) async {
    String assetSymbol = _cryptoData.containsKey(alert.assetId)
        ? _cryptoData[alert.assetId]['symbol']
        : alert.assetId.toUpperCase();

    String direction = alert.type == AlertType.above ? 'above' : 'below';

    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'price_alerts_channel',
      'Price Alerts',
      channelDescription: 'Notifications for cryptocurrency price alerts',
      importance: Importance.high,
      priority: Priority.high,
    );

    const DarwinNotificationDetails iOSDetails = DarwinNotificationDetails();

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
      iOS: iOSDetails,
    );

    await flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecond,
      'Price Alert: $assetSymbol',
      '$assetSymbol price is now $direction ${NumberFormat.currency(symbol: "\$").format(alert.targetPrice)}',
      platformDetails,
    );
  }

  // Add a new asset to portfolio
  void _addAsset(String id, String name, String symbol, double quantity, double purchasePrice, DateTime? purchaseDate) {
    setState(() {
      _portfolio.add(
        CryptoAsset(
          id: id,
          name: name,
          symbol: symbol,
          quantity: quantity,
          purchasePrice: purchasePrice,
          purchaseDate: purchaseDate ?? DateTime.now(),
        ),
      );
    });

    _savePortfolio();
    _fetchCryptoData();
  }

  // Add a price alert
  void _addPriceAlert(String assetId, String assetSymbol, double targetPrice, AlertType type) {
    setState(() {
      _priceAlerts.add(
        PriceAlert(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          assetId: assetId,
          assetSymbol: assetSymbol,
          targetPrice: targetPrice,
          type: type,
          createdAt: DateTime.now(),
        ),
      );
    });

    _savePriceAlerts();
  }

  // Show dialog to add a new asset
  void _showAddAssetDialog() {
    String? selectedCryptoId;
    String? selectedCryptoName;
    String? selectedCryptoSymbol;
    AlertType selectedAlertType = AlertType.above;
    DateTime? selectedDate;

    List<String> availableCryptos = [
      'bitcoin|Bitcoin|BTC',
      'ethereum|Ethereum|ETH',
      'binancecoin|Binance Coin|BNB',
      'ripple|XRP|XRP',
      'cardano|Cardano|ADA',
      'solana|Solana|SOL',
      'polkadot|Polkadot|DOT',
      'dogecoin|Dogecoin|DOGE',
      'avalanche-2|Avalanche|AVAX',
      'chainlink|Chainlink|LINK',
    ];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Add Crypto Asset'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: 'Select Cryptocurrency',
                        border: OutlineInputBorder(),
                      ),
                      value: selectedCryptoId,
                      items: availableCryptos.map((String crypto) {
                        List<String> parts = crypto.split('|');
                        return DropdownMenuItem<String>(
                          value: crypto,
                          child: Text('${parts[1]} (${parts[2]})'),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        if (newValue != null) {
                          List<String> parts = newValue.split('|');
                          setState(() {
                            selectedCryptoId = parts[0];
                            selectedCryptoName = parts[1];
                            selectedCryptoSymbol = parts[2];
                          });
                        }
                      },
                    ),
                    SizedBox(height: 16),
                    TextField(
                      controller: _quantityController,
                      decoration: InputDecoration(
                        labelText: 'Quantity',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                    ),
                    SizedBox(height: 16),
                    TextField(
                      controller: _purchasePriceController,
                      decoration: InputDecoration(
                        labelText: 'Purchase Price (USD)',
                        border: OutlineInputBorder(),
                        prefixText: '\$',
                      ),
                      keyboardType: TextInputType.numberWithOptions(decimal: true),
                    ),
                    SizedBox(height: 16),
                    GestureDetector(
                      onTap: () async {
                        final DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate ?? DateTime.now(),
                          firstDate: DateTime(2010),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) {
                          setState(() {
                            selectedDate = picked;
                            _purchaseDateController.text =
                                DateFormat('MMM d, yyyy').format(picked);
                          });
                        }
                      },
                      child: AbsorbPointer(
                        child: TextField(
                          controller: _purchaseDateController,
                          decoration: InputDecoration(
                            labelText: 'Purchase Date',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.calendar_today),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 16),
                    Divider(),
                    SizedBox(height: 8),
                    Text(
                      'Set Price Alert (Optional)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _alertPriceController,
                            decoration: InputDecoration(
                              labelText: 'Target Price (USD)',
                              border: OutlineInputBorder(),
                              prefixText: '\$',
                            ),
                            keyboardType: TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                        SizedBox(width: 16),
                        DropdownButton<AlertType>(
                          value: selectedAlertType,
                          items: [
                            DropdownMenuItem(
                              value: AlertType.above,
                              child: Text('Above'),
                            ),
                            DropdownMenuItem(
                              value: AlertType.below,
                              child: Text('Below'),
                            ),
                          ],
                          onChanged: (AlertType? newValue) {
                            if (newValue != null) {
                              setState(() {
                                selectedAlertType = newValue;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (selectedCryptoId != null &&
                        _quantityController.text.isNotEmpty &&
                        _purchasePriceController.text.isNotEmpty) {
                      double quantity = double.tryParse(_quantityController.text) ?? 0;
                      double purchasePrice = double.tryParse(_purchasePriceController.text) ?? 0;

                      if (quantity > 0 && purchasePrice > 0) {
                        _addAsset(
                          selectedCryptoId!,
                          selectedCryptoName!,
                          selectedCryptoSymbol!,
                          quantity,
                          purchasePrice,
                          selectedDate,
                        );

                        // Add price alert if provided
                        if (_alertPriceController.text.isNotEmpty) {
                          double alertPrice = double.tryParse(_alertPriceController.text) ?? 0;
                          if (alertPrice > 0) {
                            _addPriceAlert(
                              selectedCryptoId!,
                              selectedCryptoSymbol!,
                              alertPrice,
                              selectedAlertType,
                            );
                          }
                        }

                        // Clear controllers
                        _quantityController.clear();
                        _purchasePriceController.clear();
                        _purchaseDateController.clear();
                        _alertPriceController.clear();

                        Navigator.pop(context);
                      }
                    }
                  },
                  child: Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Show dialog to set a price alert for existing asset
  void _showAddAlertDialog(CryptoAsset asset) {
    AlertType selectedAlertType = AlertType.above;
    double? currentPrice = _cryptoData.containsKey(asset.id) ? _cryptoData[asset.id]['price'] : null;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('Set Price Alert for ${asset.symbol}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (currentPrice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: Text(
                        'Current price: ${NumberFormat.currency(symbol: "\$").format(currentPrice)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _alertPriceController,
                          decoration: InputDecoration(
                            labelText: 'Target Price (USD)',
                            border: OutlineInputBorder(),
                            prefixText: '\$',
                          ),
                          keyboardType: TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      SizedBox(width: 16),
                      DropdownButton<AlertType>(
                        value: selectedAlertType,
                        items: [
                          DropdownMenuItem(
                            value: AlertType.above,
                            child: Text('Above'),
                          ),
                          DropdownMenuItem(
                            value: AlertType.below,
                            child: Text('Below'),
                          ),
                        ],
                        onChanged: (AlertType? newValue) {
                          if (newValue != null) {
                            setState(() {
                              selectedAlertType = newValue;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _alertPriceController.clear();
                  },
                  child: Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (_alertPriceController.text.isNotEmpty) {
                      double alertPrice = double.tryParse(_alertPriceController.text) ?? 0;
                      if (alertPrice > 0) {
                        _addPriceAlert(
                          asset.id,
                          asset.symbol,
                          alertPrice,
                          selectedAlertType,
                        );
                        _alertPriceController.clear();
                        Navigator.pop(context);
                      }
                    }
                  },
                  child: Text('Set Alert'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Remove an asset from portfolio
  void _removeAsset(CryptoAsset asset) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Remove Asset'),
          content: Text('Are you sure you want to remove ${asset.name} from your portfolio?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () {
                setState(() {
                  _portfolio.remove(asset);
                });
                _savePortfolio();
                _fetchCryptoData();
                Navigator.pop(context);
              },
              child: Text('Remove'),
            ),
          ],
        );
      },
    );
  }

  // Remove a price alert
  void _removeAlert(PriceAlert alert) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Remove Alert'),
          content: Text('Are you sure you want to remove this price alert?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () {
                setState(() {
                  _priceAlerts.remove(alert);
                });
                _savePriceAlerts();
                Navigator.pop(context);
              },
              child: Text('Remove'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Portfolio Tracker'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Overview'),
            Tab(text: 'Assets'),
            Tab(text: 'Alerts'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddAssetDialog,
        child: Icon(Icons.add),
        tooltip: 'Add Asset',
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : TabBarView(
        controller: _tabController,
        children: [
          // Overview Tab
          _buildOverviewTab(),

          // Assets Tab
          _buildAssetsTab(),

          // Alerts Tab
          _buildAlertsTab(),
        ],
      ),
    );
  }

  // Build the overview tab
  Widget _buildOverviewTab() {
    return RefreshIndicator(
        onRefresh: _fetchCryptoData,
        child: SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
    padding: EdgeInsets.all(16),
    child: _portfolio.isEmpty
    ? Center(
    child: Padding(
    padding: const EdgeInsets.only(top: 100.0),
    child: Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
    Icon(
    Icons.account_balance_wallet_outlined,
    size: 80,
    color: Colors.grey[400],
    ),
    SizedBox(height: 16),
    Text(
    'Your portfolio is empty',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    ),
    ),
    SizedBox(height: 8),
    Text(
    'Tap the + button to add crypto assets',
    style: TextStyle(
    color: Colors.grey[600],
    ),
    ),
    SizedBox(height: 24),
    ElevatedButton.icon(
    onPressed: _showAddAssetDialog,
    icon: Icon(Icons.add),
    label: Text('Add Assets'),
    ),
    ],
    ),
    ),
    )
        : Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
    // Portfolio Value Card
    Card(
    elevation: 4,
    child: Padding(
    padding: EdgeInsets.all(16),
    child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
    Text(
    'Total Portfolio Value',
    style: TextStyle(
    color: Colors.grey[600],
    fontSize: 14,
    ),
    ),
    SizedBox(height: 8),
    Text(
    NumberFormat.currency(symbol: '\$', decimalDigits: 2)
        .format(_totalPortfolioValue),
    style: TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.bold,
    ),
    ),
    SizedBox(height: 16),
    Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
    Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
    Text(
    'Total Profit/Loss',
    style: TextStyle(
    color: Colors.grey[600],
    fontSize: 12,
    ),
    ),
    SizedBox(height: 4),
    Text(
    NumberFormat.currency(symbol: '\$', decimalDigits: 2)
        .format(_totalProfitLoss),
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: _totalProfitLoss >= 0 ? Colors.green : Colors.red,
    ),
    ),
    ],
    ),
    Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
    Text(
    'Percent Change',
    style: TextStyle(
    color: Colors.grey[600],
    fontSize: 12,
    ),
    ),
    SizedBox(height: 4),
    Text(
    '${_percentageChange >= 0 ? '+' : ''}${_percentageChange.toStringAsFixed(2)}%',
    style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: _percentageChange >= 0 ? Colors.green : Colors.red,
    ),
    ),
    ],
    ),
    ],
    ),
    ],
    ),
    ),
    ),
    SizedBox(height: 24),

// Portfolio Performance Chart
      Text(
        'Portfolio Performance (30 Days)',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      SizedBox(height: 8),
      Container(
        height: 200,
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: _portfolioValueData.isEmpty
            ? Center(child: Text('No data available'))
            : LineChart(
          LineChartData(
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: _totalPortfolioValue / 5,
              getDrawingHorizontalLine: (value) {
                return FlLine(
                  color: Colors.grey[300],
                  strokeWidth: 1,
                );
              },
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: 7,
                  getTitlesWidget: (value, meta) {
                    if (value % 7 != 0) return Text('');

                    // Calculate date for this point
                    DateTime now = DateTime.now();
                    DateTime date = now.subtract(Duration(days: 30 - value.toInt()));

                    return Text(
                      DateFormat('MM/dd').format(date),
                      style: TextStyle(fontSize: 10),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: _totalPortfolioValue / 5,
                  reservedSize: 40,
                  getTitlesWidget: (value, meta) {
                    return Text(
                      NumberFormat.compactCurrency(
                        symbol: '\$',
                        decimalDigits: 0,
                      ).format(value),
                      style: TextStyle(fontSize: 10),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(
              show: false,
            ),
            minX: 0,
            maxX: 31,
            minY: _portfolioValueData.map((spot) => spot.y).reduce((a, b) => a < b ? a : b) * 0.95,
            maxY: _portfolioValueData.map((spot) => spot.y).reduce((a, b) => a > b ? a : b) * 1.05,
            lineBarsData: [
              LineChartBarData(
                spots: _portfolioValueData,
                isCurved: true,
                gradient: LinearGradient(
                  colors: [
                    Colors.blue.withOpacity(0.5),
                    Colors.blue,
                  ],
                ),
                barWidth: 3,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: false,
                ),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      Colors.blue.withOpacity(0.3),
                      Colors.blue.withOpacity(0.0),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: 24),

      // Asset Allocation Chart
      Text(
        'Asset Allocation',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      SizedBox(height: 8),
      Container(
        height: 250,
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: _assetAllocationData.isEmpty
                  ? Center(child: Text('No data available'))
                  : PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 40,
                  sections: _assetAllocationData,
                ),
              ),
            ),
            if (_assetAllocationData.isNotEmpty)
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _portfolio.take(5).map((asset) {
                      if (!_cryptoData.containsKey(asset.id)) {
                        return SizedBox.shrink();
                      }

                      double currentPrice = _cryptoData[asset.id]['price'];
                      double assetValue = asset.quantity * currentPrice;
                      double percentage = (assetValue / _totalPortfolioValue) * 100;

                      int colorIndex = _portfolio.indexOf(asset) % _assetAllocationData.length;
                      Color color = _assetAllocationData[colorIndex].color;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 8),
                            Text(
                              asset.symbol,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(width: 4),
                            Text(
                              '${percentage.toStringAsFixed(1)}%',
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
          ],
        ),
      ),
      SizedBox(height: 24),

      // Best & Worst Performers
      Text(
        'Performance',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: _buildPerformanceCard(true),
          ),
          SizedBox(width: 16),
          Expanded(
            child: _buildPerformanceCard(false),
          ),
        ],
      ),
    ],
    ),
        ),
    );
  }

  // Build performance card (best or worst)
  Widget _buildPerformanceCard(bool best) {
    if (_portfolio.isEmpty || _cryptoData.isEmpty) {
      return SizedBox.shrink();
    }

    // Calculate performance for each asset
    List<Map<String, dynamic>> performanceData = [];

    for (var asset in _portfolio) {
      if (_cryptoData.containsKey(asset.id)) {
        double currentPrice = _cryptoData[asset.id]['price'];
        double profitLoss = (currentPrice - asset.purchasePrice) / asset.purchasePrice * 100;

        performanceData.add({
          'asset': asset,
          'profitLoss': profitLoss,
          'symbol': asset.symbol,
          'name': asset.name,
          'currentPrice': currentPrice,
        });
      }
    }

    // Sort by profit/loss
    performanceData.sort((a, b) => best
        ? b['profitLoss'].compareTo(a['profitLoss'])
        : a['profitLoss'].compareTo(b['profitLoss']));

    // Get top performer
    if (performanceData.isEmpty) {
      return SizedBox.shrink();
    }

    var topPerformer = performanceData.first;

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            best ? 'Best Performer' : 'Worst Performer',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
          ),
          SizedBox(height: 8),
          Text(
            topPerformer['symbol'],
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 4),
          Text(
            topPerformer['name'],
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 12),
          Text(
            NumberFormat.currency(symbol: '\$').format(topPerformer['currentPrice']),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Row(
            children: [
              Icon(
                topPerformer['profitLoss'] >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                color: topPerformer['profitLoss'] >= 0 ? Colors.green : Colors.red,
                size: 16,
              ),
              SizedBox(width: 4),
              Text(
                '${topPerformer['profitLoss'] >= 0 ? '+' : ''}${topPerformer['profitLoss'].toStringAsFixed(2)}%',
                style: TextStyle(
                  color: topPerformer['profitLoss'] >= 0 ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Build the assets tab
  Widget _buildAssetsTab() {
    return RefreshIndicator(
      onRefresh: _fetchCryptoData,
      child: _portfolio.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 80,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16),
            Text(
              'Your portfolio is empty',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Tap the + button to add crypto assets',
              style: TextStyle(
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _showAddAssetDialog,
              icon: Icon(Icons.add),
              label: Text('Add Assets'),
            ),
          ],
        ),
      )
          : ListView.builder(
        physics: AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(8),
        itemCount: _portfolio.length,
        itemBuilder: (context, index) {
          final asset = _portfolio[index];

          if (!_cryptoData.containsKey(asset.id)) {
            return SizedBox.shrink();
          }

          final currentPrice = _cryptoData[asset.id]['price'];
          final double profitLoss = (currentPrice - asset.purchasePrice) / asset.purchasePrice * 100;
          final double assetValue = asset.quantity * currentPrice;

          return Card(
            margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          if (_cryptoData[asset.id]['image'] != null)
                            Image.network(
                              _cryptoData[asset.id]['image'],
                              height: 32,
                              width: 32,
                            ),
                          SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                asset.symbol,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                asset.name,
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'alert') {
                            _showAddAlertDialog(asset);
                          } else if (value == 'remove') {
                            _removeAsset(asset);
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'alert',
                            child: Row(
                              children: [
                                Icon(Icons.notifications),
                                SizedBox(width: 8),
                                Text('Set Alert'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'remove',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Remove', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Quantity'),
                      Text(
                        asset.quantity.toString(),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Purchase Price'),
                      Text(
                        NumberFormat.currency(symbol: '\$').format(asset.purchasePrice),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Current Price'),
                      Text(
                        NumberFormat.currency(symbol: '\$').format(currentPrice),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Profit/Loss'),
                      Text(
                        '${profitLoss >= 0 ? '+' : ''}${profitLoss.toStringAsFixed(2)}%',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: profitLoss >= 0 ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Current Value',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        NumberFormat.currency(symbol: '\$').format(assetValue),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Build the alerts tab
  Widget _buildAlertsTab() {
    return RefreshIndicator(
      onRefresh: _fetchCryptoData,
      child: _priceAlerts.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_none,
              size: 80,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16),
            Text(
              'No Price Alerts',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Set alerts to get notified when prices hit your targets',
              style: TextStyle(
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      )
          : ListView.builder(
        physics: AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(8),
        itemCount: _priceAlerts.length,
        itemBuilder: (context, index) {
          final alert = _priceAlerts[index];

          return Card(
            margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
            child: ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                child: Icon(
                  alert.type == AlertType.above ? Icons.arrow_upward : Icons.arrow_downward,
                  color: Theme.of(context).primaryColor,
                ),
              ),
              title: Text(
                alert.assetSymbol,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(
                '${alert.type == AlertType.above ? 'Above' : 'Below'} ${NumberFormat.currency(symbol: '\$').format(alert.targetPrice)}',
              ),
              trailing: IconButton(
                icon: Icon(Icons.delete, color: Colors.red),
                onPressed: () => _removeAlert(alert),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _alertCheckTimer?.cancel();
    _assetNameController.dispose();
    _quantityController.dispose();
    _purchasePriceController.dispose();
    _purchaseDateController.dispose();
    _alertPriceController.dispose();
    super.dispose();
  }
}

// Model classes
class CryptoAsset {
  final String id;
  final String name;
  final String symbol;
  final double quantity;
  final double purchasePrice;
  final DateTime purchaseDate;

  CryptoAsset({
    required this.id,
    required this.name,
    required this.symbol,
    required this.quantity,
    required this.purchasePrice,
    required this.purchaseDate,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'symbol': symbol,
      'quantity': quantity,
      'purchasePrice': purchasePrice,
      'purchaseDate': purchaseDate.toIso8601String(),
    };
  }

  factory CryptoAsset.fromJson(Map<String, dynamic> json) {
    return CryptoAsset(
      id: json['id'],
      name: json['name'],
      symbol: json['symbol'],
      quantity: json['quantity'],
      purchasePrice: json['purchasePrice'],
      purchaseDate: DateTime.parse(json['purchaseDate']),
    );
  }
}

enum AlertType { above, below }

class PriceAlert {
  final String id;
  final String assetId;
  final String assetSymbol;
  final double targetPrice;
  final AlertType type;
  final DateTime createdAt;

  PriceAlert({
    required this.id,
    required this.assetId,
    required this.assetSymbol,
    required this.targetPrice,
    required this.type,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'assetId': assetId,
      'assetSymbol': assetSymbol,
      'targetPrice': targetPrice,
      'type': type == AlertType.above ? 'above' : 'below',
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory PriceAlert.fromJson(Map<String, dynamic> json) {
    return PriceAlert(
      id: json['id'],
      assetId: json['assetId'],
      assetSymbol: json['assetSymbol'],
      targetPrice: json['targetPrice'],
      type: json['type'] == 'above' ? AlertType.above : AlertType.below,
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}