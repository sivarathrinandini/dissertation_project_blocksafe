import 'package:flutter/material.dart';
import 'package:web3dart/web3dart.dart';
import 'package:http/http.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
// Use an alias for cloud_firestore to avoid the Transaction name conflict
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'dart:convert';
import 'dart:math' as math;

class TransactionPage extends StatefulWidget {
  const TransactionPage({Key? key}) : super(key: key);

  @override
  TransactionPageState createState() => TransactionPageState();
}

class TransactionPageState extends State<TransactionPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController addressController = TextEditingController();
  final TextEditingController amountController = TextEditingController();
  final TextEditingController contractAddressController =
      TextEditingController();

  // For gas calculator
  double gasPrice = 20; // Default gas price in Gwei
  int gasLimit = 21000; // Default gas limit for simple transfer

  // For tab controller
  late TabController _tabController;

  // Your Ganache credentials
  String privateKey = '';
  String myAddress = '';

  // Transaction history
  List<TransactionInfo> transactions = [];

  // Saved contacts
  List<Contact> contacts = [];

  // Smart contracts
  List<SmartContract> smartContracts = [];

  // Web3Client instance
  late Web3Client web3client;

  // Firestore instance
  final firestore.FirebaseFirestore _firestore =
      firestore.FirebaseFirestore.instance;

  // Loading states
  bool _isLoadingTransactions = true;
  bool _hasCredentials = false;
  bool _isCalculatingGas = false;
  bool _isContractLoading = false;

  @override
  void initState() {
    super.initState();
    // Initialize tab controller
    _tabController = TabController(length: 3, vsync: this);

    // Initialize Web3Client with Ganache URL
    web3client = Web3Client('http://127.0.0.1:7545', Client());

    // Load credentials first
    _loadCredentials().then((_) {
      // Set up async initialization
      _initializeApp();
    });

    // Load saved contracts
    _loadSmartContracts();
  }

  Future<void> _loadCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedAddress = prefs.getString('ganache_address');
      final savedPrivateKey = prefs.getString('ganache_private_key');

      setState(() {
        myAddress = savedAddress ?? '';
        privateKey = savedPrivateKey ?? '';
        _hasCredentials = myAddress.isNotEmpty && privateKey.isNotEmpty;
      });

      print('Loaded credentials: ${_hasCredentials ? 'YES' : 'NO'}');

      if (!_hasCredentials) {
        // Show settings dialog if no credentials are saved
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showSettingsDialog();
        });
      }
    } catch (e) {
      print('Error loading credentials: $e');
    }
  }

  Future<void> _saveCredentials(String address, String privateKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ganache_address', address);
      await prefs.setString('ganache_private_key', privateKey);

      setState(() {
        myAddress = address;
        this.privateKey = privateKey;
        _hasCredentials = true;
      });

      print('Saved credentials successfully');
    } catch (e) {
      print('Error saving credentials: $e');
    }
  }

  Future<void> _initializeApp() async {
    if (!_hasCredentials) return;

    setState(() => _isLoadingTransactions = true);

    // Load transaction history from Firestore first
    await _loadTransactionsFromFirestore();

    // Then load from local storage as backup
    await _loadTransactionHistory();

    // Then load contacts
    await _loadContacts();

    // Check balance last
    await checkBalance();

    setState(() => _isLoadingTransactions = false);
  }

  Future<void> _loadTransactionsFromFirestore() async {
    if (!_hasCredentials) return;

    try {
      // Query transactions where the sender is the current user's address
      final snapshot = await _firestore
          .collection('transactions')
          .where('from', isEqualTo: myAddress)
          .orderBy('timestamp', descending: true)
          .get();

      final List<TransactionInfo> firestoreTransactions = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        firestoreTransactions.add(TransactionInfo(
          to: data['to'] ?? '',
          amount: data['amount'] ?? '0',
          hash: data['hash'] ?? '',
          timestamp: (data['timestamp'] as firestore.Timestamp).toDate(),
        ));
      }

      setState(() {
        // Merge with existing transactions, avoiding duplicates
        final existingHashes = transactions.map((tx) => tx.hash).toSet();
        for (final tx in firestoreTransactions) {
          if (!existingHashes.contains(tx.hash)) {
            transactions.add(tx);
          }
        }
      });

      print(
          'Loaded ${firestoreTransactions.length} transactions from Firestore');
    } catch (e) {
      print('Error loading transactions from Firestore: $e');
    }
  }

  Future<void> _saveTransactionToFirestore(TransactionInfo tx) async {
    try {
      // Create a reference to the transactions collection
      final transactionsRef = _firestore.collection('transactions');

      // Add a new document with the transaction details
      await transactionsRef.add({
        'from': myAddress,
        'to': tx.to,
        'amount': tx.amount,
        'hash': tx.hash,
        'timestamp': firestore.Timestamp.fromDate(tx.timestamp),
        'chainId': 5777, // Ganache Network ID
        'gasPrice': gasPrice,
        'gasLimit': gasLimit,
      });

      print('Transaction saved to Firestore');
    } catch (e) {
      print('Error saving transaction to Firestore: $e');
    }
  }

  Future<void> _loadContacts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final contactsJson = prefs.getStringList('contacts') ?? [];

      if (contactsJson.isNotEmpty) {
        final loadedContacts = <Contact>[];

        for (final contactJson in contactsJson) {
          try {
            final decoded = jsonDecode(contactJson);
            loadedContacts.add(Contact.fromJson(decoded));
          } catch (e) {
            print('Error parsing contact: $e');
          }
        }

        setState(() {
          contacts = loadedContacts;
        });
      }
    } catch (e) {
      print('Error loading contacts: $e');
    }
  }

  Future<void> _saveContacts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final contactsJson =
          contacts.map((contact) => jsonEncode(contact.toJson())).toList();
      await prefs.setStringList('contacts', contactsJson);
    } catch (e) {
      print('Error saving contacts: $e');
    }
  }

  Future<void> _loadSmartContracts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final contractsJson = prefs.getStringList('smart_contracts') ?? [];

      if (contractsJson.isNotEmpty) {
        final loadedContracts = <SmartContract>[];

        for (final contractJson in contractsJson) {
          try {
            final decoded = jsonDecode(contractJson);
            loadedContracts.add(SmartContract.fromJson(decoded));
          } catch (e) {
            print('Error parsing contract: $e');
          }
        }

        setState(() {
          smartContracts = loadedContracts;
        });
      }
    } catch (e) {
      print('Error loading smart contracts: $e');
    }
  }

  Future<void> _saveSmartContracts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final contractsJson = smartContracts
          .map((contract) => jsonEncode(contract.toJson()))
          .toList();
      await prefs.setStringList('smart_contracts', contractsJson);
    } catch (e) {
      print('Error saving smart contracts: $e');
    }
  }

  Future<void> _loadTransactionHistory() async {
    if (myAddress.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'transactions_$myAddress';
      final transactionsJson = prefs.getStringList(key) ?? [];

      print(
          'Loading ${transactionsJson.length} transactions from storage for $myAddress');

      if (transactionsJson.isNotEmpty) {
        final loadedTransactions = <TransactionInfo>[];

        for (final txJson in transactionsJson) {
          try {
            final decoded = jsonDecode(txJson);
            loadedTransactions.add(TransactionInfo.fromJson(decoded));
          } catch (e) {
            print('Error parsing transaction: $e');
          }
        }

        setState(() {
          // Merge transactions, avoid duplicates
          final existingHashes = transactions.map((tx) => tx.hash).toSet();
          for (final tx in loadedTransactions) {
            if (!existingHashes.contains(tx.hash)) {
              transactions.add(tx);
            }
          }
        });

        print(
            'Successfully loaded ${loadedTransactions.length} transactions from local storage');
      }
    } catch (e) {
      print('Error loading transaction history: $e');
    }
  }

  Future<void> _saveTransactionHistory() async {
    if (myAddress.isEmpty) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'transactions_$myAddress';
      final transactionsJson = transactions
          .map((tx) {
            try {
              return jsonEncode(tx.toJson());
            } catch (e) {
              print('Error encoding transaction: $e');
              return null;
            }
          })
          .whereType<String>()
          .toList();

      print(
          'Saving ${transactionsJson.length} transactions to storage for $myAddress');
      await prefs.setStringList(key, transactionsJson);
    } catch (e) {
      print('Error saving transaction history: $e');
    }
  }

  void _showInstructions() {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: double.maxFinite,
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Blockchain Wallet Guide',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 10),

                  // Wallet Section
                  _instructionSection(
                    'Your Wallet',
                    'Set up your wallet credentials using your Ganache address and private key. '
                        'This allows you to check your balance and send transactions.',
                    Icons.account_balance_wallet,
                  ),
                  const SizedBox(height: 16),

                  // Send Transaction Section
                  _instructionSection(
                    'Sending Transactions',
                    'Enter a recipient address and amount to send ETH. '
                            'Use the Gas Calculator to estimate fees. Save contacts for ' +
                        'frequent recipients.',
                    Icons.send,
                  ),
                  const SizedBox(height: 16),

                  // Smart Contract Section
                  _instructionSection(
                    'Smart Contracts',
                    'Add and interact with Ethereum smart contracts. '
                            'Call read functions to query data or execute write ' +
                        'functions to update the blockchain state.',
                    Icons.code,
                  ),
                  const SizedBox(height: 16),

                  // Transaction History Section
                  _instructionSection(
                    'Transaction History',
                    'View your past transactions. All transactions are stored both '
                            'locally on your device and in the cloud via Firebase, allowing ' +
                        'you to access your history from any device.',
                    Icons.history,
                  ),
                  const SizedBox(height: 16),

                  // Block Explorer Section
                  _instructionSection(
                    'Block Explorer',
                    'View detailed transaction information using the built-in '
                            'block explorer simulation, which shows transaction status, ' +
                        'block details, and gas usage.',
                    Icons.search,
                  ),

                  const SizedBox(height: 20),
                  Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Got it!'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 40, vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _instructionSection(String title, String description, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.blue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: Colors.grey[700],
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _addToContacts() {
    if (addressController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an address first')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        final nameController = TextEditingController();
        return AlertDialog(
          title: const Text('Add to Contacts'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'Contact Name',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  setState(() {
                    contacts.add(Contact(
                      name: nameController.text,
                      address: addressController.text,
                    ));
                  });
                  _saveContacts();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Contact added successfully')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _showContactsList() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Contact',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: contacts.isEmpty
                    ? const Center(child: Text('No contacts yet'))
                    : ListView.builder(
                        itemCount: contacts.length,
                        itemBuilder: (context, index) {
                          final contact = contacts[index];
                          return ListTile(
                            title: Text(contact.name),
                            subtitle: Text(
                              '${contact.address.substring(0, 6)}...${contact.address.substring(contact.address.length - 4)}',
                            ),
                            onTap: () {
                              setState(() {
                                addressController.text = contact.address;
                              });
                              Navigator.pop(context);
                            },
                            trailing: IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () {
                                setState(() {
                                  contacts.removeAt(index);
                                });
                                _saveContacts();
                                Navigator.pop(context);
                                _showContactsList(); // Refresh the list
                              },
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showRecentTransactions() {
    if (transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No recent transactions')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Recent Recipients',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  itemCount: transactions.length,
                  itemBuilder: (context, index) {
                    final tx = transactions[index];
                    return ListTile(
                      title: Text(
                        '${tx.to.substring(0, 6)}...${tx.to.substring(tx.to.length - 4)}',
                      ),
                      subtitle: Text('Amount: ${tx.amount} ETH'),
                      onTap: () {
                        setState(() {
                          addressController.text = tx.to;
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSettingsDialog() {
    final addressController = TextEditingController(text: myAddress);
    final privateKeyController = TextEditingController(text: privateKey);

    showDialog(
      context: context,
      barrierDismissible:
          _hasCredentials, // Only allow dismissing if credentials exist
      builder: (context) {
        return AlertDialog(
          title: const Text('Wallet Settings'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Enter your Ganache wallet credentials',
                  style: TextStyle(color: Colors.grey[600]),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: addressController,
                  decoration: const InputDecoration(
                    labelText: 'Ethereum Address',
                    border: OutlineInputBorder(),
                    prefixText: '0x',
                    helperText: 'Enter your Ganache wallet address',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: privateKeyController,
                  decoration: const InputDecoration(
                    labelText: 'Private Key',
                    border: OutlineInputBorder(),
                    helperText:
                        'Enter your Ganache private key (without 0x prefix)',
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Note: These credentials are stored locally on your device.',
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          actions: [
            if (_hasCredentials)
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ElevatedButton(
              onPressed: () {
                if (addressController.text.isEmpty ||
                    privateKeyController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content:
                            Text('Please enter both address and private key')),
                  );
                  return;
                }

                // Format the address to ensure it has 0x prefix
                String address = addressController.text;
                if (!address.startsWith('0x')) {
                  address = '0x${addressController.text}';
                }

                // Format the private key to remove 0x prefix if present
                String privateKey = privateKeyController.text;
                if (privateKey.startsWith('0x')) {
                  privateKey = privateKey.substring(2);
                }

                _saveCredentials(address, privateKey).then((_) {
                  Navigator.pop(context);
                  _initializeApp();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Wallet credentials saved successfully')),
                  );
                });
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  Future<void> checkBalance() async {
    if (!_hasCredentials) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set up wallet credentials first')),
      );
      _showSettingsDialog();
      return;
    }

    try {
      final balance =
          await web3client.getBalance(EthereumAddress.fromHex(myAddress));
      print('Current balance: ${balance.getValueInUnit(EtherUnit.ether)} ETH');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  'Balance: ${balance.getValueInUnit(EtherUnit.ether)} ETH')),
        );
      }
    } catch (e) {
      print('Error checking balance: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error checking balance: ${e.toString()}')),
        );
      }
    }
  }

  Future<void> _estimateGas() async {
    if (!_hasCredentials ||
        addressController.text.isEmpty ||
        amountController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter recipient address and amount')),
      );
      return;
    }

    setState(() {
      _isCalculatingGas = true;
    });

    try {
      // Try to estimate gas
      final gasEstimate = await web3client.estimateGas(
        sender: EthereumAddress.fromHex(myAddress),
        to: EthereumAddress.fromHex(addressController.text),
        value: EtherAmount.fromUnitAndValue(
          EtherUnit.ether,
          double.parse(amountController.text),
        ),
      );

      // Get current gas price
      final currentGasPrice = await web3client.getGasPrice();

      setState(() {
        gasLimit = gasEstimate.toInt();
        gasPrice = currentGasPrice.getValueInUnit(EtherUnit.gwei);
        _isCalculatingGas = false;
      });

      _showGasSettingsDialog();
    } catch (e) {
      setState(() {
        _isCalculatingGas = false;
      });

      print('Error estimating gas: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error estimating gas: ${e.toString()}')),
        );
      }
    }
  }

  void _showGasSettingsDialog() {
    double localGasPrice = gasPrice;
    int localGasLimit = gasLimit;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            // Calculate total cost
            final gasCost = localGasPrice *
                localGasLimit /
                1000000000; // Convert from Gwei to ETH
            final transactionAmount =
                double.tryParse(amountController.text) ?? 0;
            final totalCost = transactionAmount + gasCost;

            return AlertDialog(
              title: const Text('Gas Settings'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Gas Price (Gwei)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      const Text('Slow'),
                      Expanded(
                        child: Slider(
                          value: localGasPrice,
                          min: 1,
                          max: 100,
                          divisions: 99,
                          label: localGasPrice.toStringAsFixed(1),
                          onChanged: (value) {
                            setState(() {
                              localGasPrice = value;
                            });
                          },
                        ),
                      ),
                      const Text('Fast'),
                    ],
                  ),
                  Text('${localGasPrice.toStringAsFixed(1)} Gwei'),
                  const SizedBox(height: 16),
                  const Text(
                    'Gas Limit',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Row(
                    children: [
                      const Text('Low'),
                      Expanded(
                        child: Slider(
                          value: localGasLimit.toDouble(),
                          min: 21000,
                          max: 100000,
                          divisions: 79,
                          label: localGasLimit.toString(),
                          onChanged: (value) {
                            setState(() {
                              localGasLimit = value.toInt();
                            });
                          },
                        ),
                      ),
                      const Text('High'),
                    ],
                  ),
                  Text('$localGasLimit units'),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Transaction Amount:'),
                      Text('$transactionAmount ETH'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Estimated Gas Cost:'),
                      Text('${gasCost.toStringAsFixed(6)} ETH'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Cost:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${totalCost.toStringAsFixed(6)} ETH',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Note: Higher gas price means faster transaction confirmation.',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    this.setState(() {
                      gasPrice = localGasPrice;
                      gasLimit = localGasLimit;
                    });
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Gas settings updated')),
                    );
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showTransactionExplorer(String txHash) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Transaction Submitted'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                  'Your transaction has been submitted to the blockchain.'),
              const SizedBox(height: 16),
              const Text('Transaction Hash:'),
              SelectableText(txHash,
                  style: const TextStyle(fontFamily: 'monospace')),
              const SizedBox(height: 20),
              const Text('View transaction details in a block explorer:'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                // In a real app, link to Etherscan or similar explorer
                // For Ganache, we'll show a simulated explorer
                _showBlockExplorerSimulation(txHash);
              },
              child: const Text('View in Explorer'),
            ),
          ],
        );
      },
    );
  }

  void _showBlockExplorerSimulation(String txHash) {
    // Find the transaction in our history
    final tx = transactions.firstWhere(
      (tx) => tx.hash == txHash,
      orElse: () => TransactionInfo(
        to: 'Unknown',
        amount: '0',
        hash: txHash,
        timestamp: DateTime.now(),
      ),
    );

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          child: Container(
            width: double.maxFinite,
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.search, size: 24),
                    const SizedBox(width: 8),
                    Text(
                      'Block Explorer',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  'Transaction Details',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                _explorerDetailRow('Transaction Hash:', tx.hash),
                const Divider(height: 30),
                _explorerDetailRow('Status:', 'Success ✓'),
                _explorerDetailRow(
                    'Block:', '${1000000 + math.Random().nextInt(9999)}'),
                _explorerDetailRow('Timestamp:', _formatDate(tx.timestamp)),
                const Divider(height: 30),
                _explorerDetailRow('From:', myAddress),
                _explorerDetailRow('To:', tx.to),
                _explorerDetailRow('Value:', '${tx.amount} ETH'),
                const Divider(height: 30),
                _explorerDetailRow(
                    'Gas Price:', '${gasPrice.toStringAsFixed(1)} Gwei'),
                _explorerDetailRow('Gas Limit:', '$gasLimit'),
                _explorerDetailRow(
                    'Gas Used:', '${gasLimit - math.Random().nextInt(5000)}'),
                const Divider(height: 30),
                Center(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _explorerDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _addSmartContract() {
    showDialog(
      context: context,
      builder: (context) {
        final nameController = TextEditingController();
        final addressController = TextEditingController();
        final abiController = TextEditingController();

        return AlertDialog(
          title: const Text('Add Smart Contract'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Contract Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: addressController,
                  decoration: const InputDecoration(
                    labelText: 'Contract Address',
                    border: OutlineInputBorder(),
                    prefixText: '0x',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: abiController,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Contract ABI (JSON)',
                    border: OutlineInputBorder(),
                    hintText:
                        '[{"inputs":[],"name":"get","outputs":[{"name":"","type":"uint256"}],"type":"function"}]',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isEmpty ||
                    addressController.text.isEmpty ||
                    abiController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please fill in all fields')),
                  );
                  return;
                }

                try {
                  // Validate ABI by parsing JSON
                  final jsonAbi = jsonDecode(abiController.text);

                  // Format address
                  String address = addressController.text;
                  if (!address.startsWith('0x')) {
                    address = '0x$address';
                  }

                  setState(() {
                    smartContracts.add(SmartContract(
                      name: nameController.text,
                      address: address,
                      abi: abiController.text,
                    ));
                  });

                  _saveSmartContracts();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Smart contract added successfully')),
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Invalid ABI format: ${e.toString()}')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _interactWithSmartContract(SmartContract contract) {
    setState(() {
      _isContractLoading = true;
    });

    try {
      // Parse ABI
      final jsonAbi = jsonDecode(contract.abi);

      // Create a DeployedContract instance
      final deployedContract = DeployedContract(
        ContractAbi.fromJson(jsonEncode(jsonAbi), contract.name),
        EthereumAddress.fromHex(contract.address),
      );

      // Extract functions from ABI
      final functions = <ContractFunction>[];
      for (var item in jsonAbi) {
        if (item['type'] == 'function') {
          functions.add(deployedContract.function(item['name']));
        }
      }

      setState(() {
        _isContractLoading = false;
      });

      _showContractFunctions(contract, deployedContract, functions);
    } catch (e) {
      setState(() {
        _isContractLoading = false;
      });

      print('Error loading contract: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading contract: ${e.toString()}')),
      );
    }
  }

  void _showContractFunctions(
    SmartContract contract,
    DeployedContract deployedContract,
    List<ContractFunction> functions,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        contract.name,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  Text(
                    'Address: ${contract.address}',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Available Functions',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: functions.isEmpty
                        ? const Center(
                            child: Text('No functions found in this contract'),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: functions.length,
                            itemBuilder: (context, index) {
                              final function = functions[index];
                              return Card(
                                margin: const EdgeInsets.symmetric(vertical: 8),
                                child: ListTile(
                                  title: Text(function.name),
                                  subtitle: Text(
                                    'Function Type: ${function.isConstant ? 'Read (View)' : 'Write (Transaction)'}',
                                  ),
                                  trailing: const Icon(Icons.arrow_forward_ios),
                                  onTap: () {
                                    Navigator.pop(context);
                                    _callContractFunction(
                                        contract, deployedContract, function);
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _callContractFunction(
    SmartContract contract,
    DeployedContract deployedContract,
    ContractFunction function,
  ) {
    // Get function inputs from ABI
    final jsonAbi = jsonDecode(contract.abi);
    final functionAbi = jsonAbi.firstWhere(
      (item) => item['name'] == function.name && item['type'] == 'function',
      orElse: () => {},
    );

    if (functionAbi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Function definition not found in ABI')),
      );
      return;
    }

    final inputs = functionAbi['inputs'] ?? [];
    final outputs = functionAbi['outputs'] ?? [];

    // Create controllers for input values
    final inputControllers = <TextEditingController>[];
    for (var i = 0; i < inputs.length; i++) {
      inputControllers.add(TextEditingController());
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Call ${function.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (inputs.isEmpty)
                  const Text('This function takes no parameters')
                else
                  ...List.generate(inputs.length, (i) {
                    final input = inputs[i];
                    final paramName = input['name'] ?? 'param$i';
                    final paramType = input['type'] ?? 'unknown';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextField(
                        controller: inputControllers[i],
                        decoration: InputDecoration(
                          labelText: '$paramName ($paramType)',
                          border: const OutlineInputBorder(),
                          helperText: 'Enter a $paramType value',
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                if (outputs.isNotEmpty) ...[
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text(
                    'Return Type:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  ...outputs.map((output) {
                    final paramName = output['name'] != null &&
                            output['name'].toString().isNotEmpty
                        ? output['name']
                        : 'result';
                    final paramType = output['type'] ?? 'unknown';

                    return Text('$paramName: $paramType');
                  }),
                ],
                const SizedBox(height: 8),
                if (!function.isConstant)
                  Text(
                    'Note: This is a state-changing function that will require gas fees.',
                    style: TextStyle(
                      color: Colors.orange[800],
                      fontStyle: FontStyle.italic,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);

                // Parse input values
                final inputValues = <dynamic>[];
                for (var i = 0; i < inputs.length; i++) {
                  final input = inputs[i];
                  final type = input['type'] ?? '';
                  final value = inputControllers[i].text;

                  try {
                    if (type.startsWith('uint')) {
                      inputValues.add(BigInt.parse(value));
                    } else if (type.startsWith('int')) {
                      inputValues.add(BigInt.parse(value));
                    } else if (type == 'bool') {
                      inputValues.add(value.toLowerCase() == 'true');
                    } else if (type == 'address') {
                      inputValues.add(EthereumAddress.fromHex(value));
                    } else {
                      inputValues.add(value);
                    }
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content:
                              Text('Error parsing input: ${e.toString()}')),
                    );
                    return;
                  }
                }

                // Execute function call
                if (function.isConstant) {
                  _executeReadFunction(deployedContract, function, inputValues);
                } else {
                  _executeWriteFunction(
                      deployedContract, function, inputValues);
                }
              },
              child: Text(function.isConstant ? 'Query' : 'Execute'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _executeReadFunction(
    DeployedContract contract,
    ContractFunction function,
    List<dynamic> params,
  ) async {
    try {
      final result = await web3client.call(
        contract: contract,
        function: function,
        params: params,
      );

      _showFunctionResult(function.name, result);
    } catch (e) {
      print('Error calling function: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  Future<void> _executeWriteFunction(
    DeployedContract contract,
    ContractFunction function,
    List<dynamic> params,
  ) async {
    if (!_hasCredentials) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set up wallet credentials first')),
      );
      _showSettingsDialog();
      return;
    }

    try {
      final credentials = EthPrivateKey.fromHex(privateKey);

      // Get the current gas price
      final gasPrice = await web3client.getGasPrice();

      final transaction = await web3client.sendTransaction(
        credentials,
        Transaction.callContract(
          contract: contract,
          function: function,
          parameters: params,
          gasPrice: gasPrice,
          maxGas: 2000000, // Higher gas limit for contract interaction
        ),
        chainId: 1337, // Ganache Chain ID for EIP-155 signing (different from Network ID 5777)
      );

      // Create transaction info
      final txInfo = TransactionInfo(
        to: contract.address.hex,
        amount: '0', // Contract calls might not transfer ETH
        hash: transaction,
        timestamp: DateTime.now(),
      );

      // Add to transaction history
      setState(() {
        transactions.add(txInfo);
      });

      // Save to Firestore
      await _saveTransactionToFirestore(txInfo);

      // Save to local storage
      await _saveTransactionHistory();

      // Show success and transaction hash
      _showSuccessDialog(txInfo);

      // Also show in explorer
      _showTransactionExplorer(transaction);
    } catch (e) {
      print('Error sending transaction: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  void _showFunctionResult(String functionName, List<dynamic> result) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Result: $functionName'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Return Values:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...result.asMap().entries.map((entry) {
                final i = entry.key;
                final value = entry.value;

                String displayValue;
                if (value is BigInt) {
                  displayValue = value.toString();
                } else if (value is EthereumAddress) {
                  displayValue = value.hex;
                } else {
                  displayValue = value.toString();
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Output $i:',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(displayValue),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void _showSuccessDialog(TransactionInfo tx) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.0),
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.grey[900],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green.withOpacity(0.1),
                  ),
                  child: const Icon(
                    Icons.check_circle,
                    color: Colors.green,
                    size: 80,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Transaction Complete!',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tx.amount != '0'
                      ? '${tx.amount} ETH sent successfully'
                      : 'Contract call successful',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'To:',
                      style: TextStyle(color: Colors.grey),
                    ),
                    Text(
                      '${tx.to.substring(0, 8)}...${tx.to.substring(tx.to.length - 6)}',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Transaction Hash:',
                      style: TextStyle(color: Colors.grey),
                    ),
                    Text(
                      '${tx.hash.substring(0, 8)}...',
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> sendTransaction() async {
    if (!_hasCredentials) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please set up wallet credentials first')),
      );
      _showSettingsDialog();
      return;
    }

    try {
      if (addressController.text.isEmpty || amountController.text.isEmpty) {
        throw Exception('Please fill in all fields');
      }

      // Convert private key to credentials
      final credentials = EthPrivateKey.fromHex(privateKey);

      // Get the current gas price if not already set
      final currentGasPrice = EtherAmount.fromUnitAndValue(
        EtherUnit.gwei,
        gasPrice.toInt(),
      );

      // Convert amount to Wei
      final amount = EtherAmount.fromUnitAndValue(
        EtherUnit.ether,
        double.parse(amountController.text),
      );

      // Check account balance before transaction
      final balance =
          await web3client.getBalance(EthereumAddress.fromHex(myAddress));
      print('Current balance: ${balance.getValueInUnit(EtherUnit.ether)} ETH');

      // Calculate total cost (amount + gas)
      final gasCost = currentGasPrice.getInWei * BigInt.from(gasLimit);
      final totalCost = amount.getInWei + gasCost;

      if (balance.getInWei < totalCost) {
        throw Exception(
            'Insufficient funds: You need at least ${EtherAmount.fromBigInt(EtherUnit.wei, totalCost).getValueInUnit(EtherUnit.ether)} ETH');
      }

      // Create transaction with explicit gas parameters
      final transaction = await web3client.sendTransaction(
        credentials,
        Transaction(
          to: EthereumAddress.fromHex(addressController.text),
          value: amount,
          gasPrice: currentGasPrice,
          maxGas: gasLimit,
        ),
        chainId: 1337, // Ganache Chain ID for EIP-155 signing (different from Network ID 5777)
      );

      // Create transaction info
      final txInfo = TransactionInfo(
        to: addressController.text,
        amount: amountController.text,
        hash: transaction,
        timestamp: DateTime.now(),
      );

      // Add transaction to history
      setState(() {
        transactions.add(txInfo);
      });

      // Save to Firestore
      await _saveTransactionToFirestore(txInfo);

      // Save transaction history to local storage
      await _saveTransactionHistory();

      // Clear input fields
      addressController.clear();
      amountController.clear();

      // Show success dialog
      _showSuccessDialog(txInfo);

      // Show in transaction explorer
      _showTransactionExplorer(transaction);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Balance Card
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Your Wallet',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.help_outline),
                            onPressed: _showInstructions,
                            tooltip: 'How it works',
                          ),
                          IconButton(
                            icon: const Icon(Icons.settings),
                            onPressed: _showSettingsDialog,
                            tooltip: 'Wallet Settings',
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _hasCredentials
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Address: $myAddress'),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: checkBalance,
                              child: const Text('Check Balance'),
                              style: ElevatedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ],
                        )
                      : Center(
                          child: ElevatedButton.icon(
                            onPressed: _showSettingsDialog,
                            icon: const Icon(Icons.account_balance_wallet),
                            label: const Text('Set Up Wallet'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                  vertical: 12, horizontal: 24),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),

          // Transaction Tabs
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: Column(
              children: [
                TabBar(
                  controller: _tabController,
                  tabs: const [
                    Tab(text: 'Send ETH'),
                    Tab(text: 'Smart Contracts'),
                    Tab(text: 'History'),
                  ],
                ),
                SizedBox(
                  height: 360, // Fixed height for the tab content
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Send ETH Tab
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Send Transaction',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: addressController,
                              decoration: const InputDecoration(
                                labelText: 'Recipient Address',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton.icon(
                                  icon: const Icon(Icons.person_add),
                                  label: const Text('Add to Contacts'),
                                  onPressed: _addToContacts,
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.contacts),
                                  label: const Text('Contacts'),
                                  onPressed: _showContactsList,
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.history),
                                  label: const Text('Recent'),
                                  onPressed: _showRecentTransactions,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: amountController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Amount (ETH)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: _isCalculatingGas
                                      ? const Center(
                                          child: CircularProgressIndicator())
                                      : ElevatedButton.icon(
                                          onPressed: _estimateGas,
                                          icon: const Icon(Icons.calculate),
                                          label: const Text('Gas Calculator'),
                                          style: ElevatedButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 16),
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: _hasCredentials
                                        ? sendTransaction
                                        : _showSettingsDialog,
                                    child: Text(_hasCredentials
                                        ? 'Send'
                                        : 'Set Up Wallet First'),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 16),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: Text(
                                'Gas: ${gasPrice.toStringAsFixed(1)} Gwei, Limit: $gasLimit',
                                style: TextStyle(
                                    color: Colors.grey[600], fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Smart Contracts Tab
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Smart Contracts',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold),
                                ),
                                ElevatedButton.icon(
                                  onPressed: _addSmartContract,
                                  icon: const Icon(Icons.add),
                                  label: const Text('Add Contract'),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Expanded(
                              child: _isContractLoading
                                  ? const Center(
                                      child: CircularProgressIndicator())
                                  : smartContracts.isEmpty
                                      ? const Center(
                                          child: Text(
                                              'No smart contracts added yet'),
                                        )
                                      : ListView.builder(
                                          itemCount: smartContracts.length,
                                          itemBuilder: (context, index) {
                                            final contract =
                                                smartContracts[index];
                                            return Card(
                                              margin: const EdgeInsets.only(
                                                  bottom: 8),
                                              child: ListTile(
                                                title: Text(contract.name),
                                                subtitle: Text(
                                                  '${contract.address.substring(0, 8)}...${contract.address.substring(contract.address.length - 6)}',
                                                ),
                                                trailing: IconButton(
                                                  icon:
                                                      const Icon(Icons.delete),
                                                  onPressed: () {
                                                    setState(() {
                                                      smartContracts
                                                          .removeAt(index);
                                                    });
                                                    _saveSmartContracts();
                                                  },
                                                ),
                                                onTap: () =>
                                                    _interactWithSmartContract(
                                                        contract),
                                              ),
                                            );
                                          },
                                        ),
                            ),
                          ],
                        ),
                      ),

                      // History Tab
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Transaction History',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 16),
                            Expanded(
                              child: !_hasCredentials
                                  ? const Center(
                                      child: Text(
                                          'Set up your wallet to view transaction history'),
                                    )
                                  : _isLoadingTransactions
                                      ? const Center(
                                          child: CircularProgressIndicator())
                                      : transactions.isEmpty
                                          ? const Center(
                                              child:
                                                  Text('No transactions yet'),
                                            )
                                          : ListView.builder(
                                              itemCount: transactions.length,
                                              itemBuilder: (context, index) {
                                                final tx = transactions[index];
                                                return _buildTransactionCard(
                                                    tx);
                                              },
                                            ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionCard(TransactionInfo tx) {
    // Safely handle string operations
    String displayAddress = 'Unknown';
    if (tx.to.length > 10) {
      displayAddress =
          '${tx.to.substring(0, 6)}...${tx.to.substring(tx.to.length - 4)}';
    } else {
      displayAddress = tx.to;
    }

    String displayHash = 'Unknown';
    if (tx.hash.length > 10) {
      displayHash = '${tx.hash.substring(0, 10)}...';
    } else {
      displayHash = tx.hash;
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        title: Text('To: $displayAddress'),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Amount: ${tx.amount} ETH'),
            Text('Hash: $displayHash'),
            Text('Time: ${_formatDate(tx.timestamp)}'),
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.open_in_new),
          onPressed: () => _showTransactionExplorer(tx.hash),
          tooltip: 'View in Explorer',
        ),
        onTap: () {
          _showTransactionDetails(tx);
        },
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute}';
  }

  void _showTransactionDetails(TransactionInfo tx) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Transaction Details'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('To: ${tx.to}'),
              const SizedBox(height: 8),
              Text('Amount: ${tx.amount} ETH'),
              const SizedBox(height: 8),
              Text('Hash: ${tx.hash}'),
              const SizedBox(height: 8),
              Text('Time: ${_formatDate(tx.timestamp)}'),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                addressController.text = tx.to;
                Navigator.pop(context);
                _tabController.animateTo(0); // Switch to send tab
              },
              child: const Text('Send Again'),
            ),
            TextButton(
              onPressed: () => _showTransactionExplorer(tx.hash),
              child: const Text('View in Explorer'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    web3client.dispose();
    addressController.dispose();
    amountController.dispose();
    contractAddressController.dispose();
    _tabController.dispose();
    super.dispose();
  }
}

class TransactionInfo {
  final String to;
  final String amount;
  final String hash;
  final DateTime timestamp;

  TransactionInfo({
    required this.to,
    required this.amount,
    required this.hash,
    required this.timestamp,
  });

  // Improved toJson method
  Map<String, dynamic> toJson() {
    return {
      'to': to,
      'amount': amount,
      'hash': hash,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  // Improved fromJson factory
  factory TransactionInfo.fromJson(Map<String, dynamic> json) {
    return TransactionInfo(
      to: json['to'] ?? '',
      amount: json['amount'] ?? '0',
      hash: json['hash'] ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'])
          : DateTime.now(),
    );
  }
}

class Contact {
  final String name;
  final String address;

  Contact({
    required this.name,
    required this.address,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'address': address,
    };
  }

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      name: json['name'] ?? '',
      address: json['address'] ?? '',
    );
  }
}

class SmartContract {
  final String name;
  final String address;
  final String abi;

  SmartContract({
    required this.name,
    required this.address,
    required this.abi,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'address': address,
      'abi': abi,
    };
  }

  factory SmartContract.fromJson(Map<String, dynamic> json) {
    return SmartContract(
      name: json['name'] ?? '',
      address: json['address'] ?? '',
      abi: json['abi'] ?? '[]',
    );
  }
}
