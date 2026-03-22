import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web3dart/web3dart.dart';
import 'dart:convert';

const _rpcUrl = 'https://sepolia.infura.io/v3/5af4dc1c7bc24f779ae4843a44569c03';
const _etherscanApi = 'https://api-sepolia.etherscan.io/api';

class Transaction {
  final String hash;
  final String from;
  final String receiver;
  final double amount;
  final DateTime timestamp;
  final String status;
  final String confirmations;

  Transaction({
    required this.hash,
    required this.from,
    required this.receiver,
    required this.amount,
    required this.timestamp,
    required this.status,
    required this.confirmations,
  });
}

class WalletProvider with ChangeNotifier {
  double _balance = 0;
  String _address = '';
  bool _loadingBalance = false;
  bool _loadingTx = false;
  final List<Transaction> _transactions = [];

  late Web3Client _client;

  WalletProvider() {
    _client = Web3Client(_rpcUrl, http.Client());
  }

  double get balance => _balance;
  String get address => _address;
  bool get loadingBalance => _loadingBalance;
  bool get loadingTx => _loadingTx;
  List<Transaction> get transactions => List.unmodifiable(_transactions);

  void setAddress(String addr) {
    _address = addr;
    notifyListeners();
    if (addr.isNotEmpty) refresh();
  }

  Future<void> refresh() async {
    await Future.wait([refreshBalance(), fetchTransactions()]);
  }

  Future<void> refreshBalance() async {
    if (_address.isEmpty) return;
    _loadingBalance = true;
    notifyListeners();
    try {
      final ethAddress = EthereumAddress.fromHex(_address);
      final wei = await _client.getBalance(ethAddress);
      _balance = wei.getValueInUnit(EtherUnit.ether);
    } catch (e) {
      debugPrint('Balance fetch error: $e');
    }
    _loadingBalance = false;
    notifyListeners();
  }

  Future<void> fetchTransactions() async {
    if (_address.isEmpty) return;
    _loadingTx = true;
    notifyListeners();
    try {
      final uri = Uri.parse(
        '$_etherscanApi?module=account&action=txlist'
        '&address=$_address&startblock=0&endblock=latest'
        '&page=1&offset=20&sort=desc',
      );
      final res = await http.get(uri);
      final data = jsonDecode(res.body);
      if (data['status'] == '1') {
        final results = data['result'] as List;
        _transactions.clear();
        for (final tx in results) {
          final weiValue = BigInt.tryParse(tx['value'] ?? '0') ?? BigInt.zero;
          final eth = weiValue.toDouble() / 1e18;
          final isOut = (tx['from'] as String).toLowerCase() ==
              _address.toLowerCase();
          final confirmations = int.tryParse(tx['confirmations'] ?? '0') ?? 0;
          final toAddr = (tx['to'] as String?) ?? '';
          _transactions.add(Transaction(
            hash: tx['hash'] ?? '',
            from: tx['from'] ?? '',
            receiver: toAddr,
            amount: isOut ? -eth : eth,
            timestamp: DateTime.fromMillisecondsSinceEpoch(
              (int.tryParse(tx['timeStamp'] ?? '0') ?? 0) * 1000,
            ),
            status: tx['isError'] == '1'
                ? 'Failed'
                : confirmations >= 6
                    ? 'Confirmed'
                    : 'Pending',
            confirmations: '$confirmations',
          ));
        }
      } else {
        debugPrint('Etherscan response: ${data['message']}');
      }
    } catch (e) {
      debugPrint('Tx fetch error: $e');
    }
    _loadingTx = false;
    notifyListeners();
  }
}
