import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:web3dart/web3dart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';
import 'app_theme.dart';
import 'wallet_provider.dart' as wp;

// ── Sepolia config ────────────────────────────────────────────────────────────
const _rpcUrl =
    'https://sepolia.infura.io/v3/5af4dc1c7bc24f779ae4843a44569c03';
const _chainId = 11155111;

class SendReceiveScreen extends StatefulWidget {
  const SendReceiveScreen({super.key});

  @override
  State<SendReceiveScreen> createState() => _SendReceiveScreenState();
}

class _SendReceiveScreenState extends State<SendReceiveScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: const Text('Send / Receive'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(icon: Icon(Icons.arrow_upward_rounded), text: 'Send ETH'),
            Tab(icon: Icon(Icons.arrow_downward_rounded), text: 'Receive'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _SendTab(),
          _ReceiveTab(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SEND TAB
// ─────────────────────────────────────────────────────────────────────────────

class _SendTab extends StatefulWidget {
  const _SendTab();

  @override
  State<_SendTab> createState() => _SendTabState();
}

class _SendTabState extends State<_SendTab> {
  final _toCtrl = TextEditingController();
  final _amtCtrl = TextEditingController();
  final _pkCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _sending = false;
  String _status = '';
  String _txHash = '';
  bool _success = false;
  bool _showPk = false;

  late Web3Client _client;

  @override
  void initState() {
    super.initState();
    _client = Web3Client(_rpcUrl, http.Client());
    _loadSavedKey();
  }

  Future<void> _loadSavedKey() async {
    final prefs = await SharedPreferences.getInstance();
    final pk = prefs.getString('sepolia_private_key') ?? '';
    if (pk.isNotEmpty) setState(() => _pkCtrl.text = pk);
  }

  Future<void> _savePk(String pk) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sepolia_private_key', pk);
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _status = 'Preparing transaction…';
      _txHash = '';
      _success = false;
    });

    try {
      await _savePk(_pkCtrl.text.trim());

      final creds = EthPrivateKey.fromHex(_pkCtrl.text.trim());
      final to = EthereumAddress.fromHex(_toCtrl.text.trim());
      final amount = EtherAmount.fromUnitAndValue(
        EtherUnit.szabo,
        (double.parse(_amtCtrl.text.trim()) * 1e6).toInt(),
      );

      setState(() => _status = 'Getting gas price…');
      final gasPrice = await _client.getGasPrice();

      setState(() => _status = 'Signing & broadcasting…');
      final hash = await _client.sendTransaction(
        creds,
        Transaction(
          to: to,
          value: amount,
          gasPrice: gasPrice,
          maxGas: 21000,
        ),
        chainId: _chainId,
      );

      setState(() {
        _txHash = hash;
        _success = true;
        _status = 'Transaction sent!';
        _sending = false;
      });
      // Refresh dashboard balance + transactions
      if (mounted) {
        Provider.of<wp.WalletProvider>(context, listen: false).refresh();
      }
    } catch (e) {
      setState(() {
        _status = 'Error: ${e.toString().replaceFirst('Exception: ', '')}';
        _sending = false;
        _success = false;
      });
    }
  }

  @override
  void dispose() {
    _toCtrl.dispose();
    _amtCtrl.dispose();
    _pkCtrl.dispose();
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Network badge
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.infoLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: AppTheme.info, size: 8),
                  SizedBox(width: 6),
                  Text('Sepolia Testnet',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.info)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Recipient
            const _FieldLabel('Recipient Address'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _toCtrl,
              decoration: InputDecoration(
                hintText: '0x...',
                prefixIcon: const Icon(Icons.account_circle_outlined,
                    color: AppTheme.textSecondary),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.paste_rounded,
                      color: AppTheme.primary),
                  tooltip: 'Paste',
                  onPressed: () async {
                    final d = await Clipboard.getData('text/plain');
                    if (d?.text != null) _toCtrl.text = d!.text!;
                  },
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Required';
                if (!v.trim().startsWith('0x') || v.trim().length != 42) {
                  return 'Invalid Ethereum address';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Amount
            const _FieldLabel('Amount (ETH)'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _amtCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                hintText: '0.001',
                prefixIcon: Icon(Icons.toll_rounded,
                    color: AppTheme.textSecondary),
                suffixText: 'ETH',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Required';
                final n = double.tryParse(v.trim());
                if (n == null || n <= 0) return 'Enter a valid amount';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Private Key
            const _FieldLabel('Your Private Key'),
            const SizedBox(height: 6),
            TextFormField(
              controller: _pkCtrl,
              obscureText: !_showPk,
              decoration: InputDecoration(
                hintText: 'Enter your Sepolia private key',
                prefixIcon: const Icon(Icons.vpn_key_rounded,
                    color: AppTheme.textSecondary),
                suffixIcon: IconButton(
                  icon: Icon(
                    _showPk
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: AppTheme.textSecondary,
                  ),
                  onPressed: () =>
                      setState(() => _showPk = !_showPk),
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Required';
                final clean = v.trim().replaceFirst('0x', '');
                if (clean.length != 64) return 'Invalid private key (64 hex chars)';
                return null;
              },
            ),
            const SizedBox(height: 4),
            const Text(
              '🔒 Stored locally on your device only. Never shared.',
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 28),

            // Send button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded),
                label: Text(_sending ? 'Sending…' : 'Send ETH'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.sendColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),

            // Status / Result
            if (_status.isNotEmpty) ...[
              const SizedBox(height: 20),
              _TxStatus(
                  status: _status,
                  txHash: _txHash,
                  success: _success),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RECEIVE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _ReceiveTab extends StatefulWidget {
  const _ReceiveTab();

  @override
  State<_ReceiveTab> createState() => _ReceiveTabState();
}

class _ReceiveTabState extends State<_ReceiveTab> {
  final _addrCtrl = TextEditingController();
  String _address = '';

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel('Your Wallet Address'),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _addrCtrl,
                  decoration: const InputDecoration(
                    hintText: '0x...',
                    prefixIcon: Icon(Icons.account_circle_outlined,
                        color: AppTheme.textSecondary),
                  ),
                  onChanged: (v) => setState(() => _address = v.trim()),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: () =>
                    setState(() => _address = _addrCtrl.text.trim()),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  backgroundColor: AppTheme.receiveColor,
                ),
                child: const Text('Generate'),
              ),
            ],
          ),

          if (_address.startsWith('0x') && _address.length == 42) ...[
            const SizedBox(height: 32),
            Center(
              child: Column(
                children: [
                  const Text('Scan to send ETH to this address',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppTheme.textSecondary)),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusLg),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: QrImageView(
                      data: _address,
                      version: QrVersions.auto,
                      size: 220,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: AppTheme.primary,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Address display
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius:
                          BorderRadius.circular(AppTheme.radiusMd),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _address,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(
                                ClipboardData(text: _address));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content:
                                    const Text('Address copied!'),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(10)),
                                duration:
                                    const Duration(seconds: 1),
                              ),
                            );
                          },
                          child: const Icon(Icons.copy_rounded,
                              color: AppTheme.primary, size: 18),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  StatusBadge.info('Sepolia Testnet'),
                ],
              ),
            ),
          ] else if (_addrCtrl.text.isNotEmpty) ...[
            const SizedBox(height: 16),
            const InfoCard(
              title: 'Invalid Address',
              body:
                  'Please enter a valid Ethereum address starting with 0x (42 characters).',
              color: AppTheme.error,
              icon: Icons.error_outline_rounded,
            ),
          ] else ...[
            const SizedBox(height: 32),
            Center(
              child: Column(
                children: [
                  Icon(Icons.qr_code_2_rounded,
                      size: 80, color: AppTheme.textHint),
                  const SizedBox(height: 16),
                  const Text('Enter your address above',
                      style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 15)),
                  const SizedBox(height: 4),
                  const Text(
                      'A QR code will be generated for easy sharing',
                      style: TextStyle(
                          color: AppTheme.textHint, fontSize: 13)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────

class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppTheme.textPrimary,
        ));
  }
}

class _TxStatus extends StatelessWidget {
  final String status;
  final String txHash;
  final bool success;

  const _TxStatus(
      {required this.status, required this.txHash, required this.success});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: success ? AppTheme.successLight : AppTheme.errorLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(
            color: success ? AppTheme.success : AppTheme.error),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                success
                    ? Icons.check_circle_rounded
                    : Icons.error_rounded,
                color: success ? AppTheme.success : AppTheme.error,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(status,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: success ? AppTheme.success : AppTheme.error,
                      fontSize: 14,
                    )),
              ),
            ],
          ),
          if (txHash.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Transaction Hash:',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary)),
            const SizedBox(height: 4),
            HexDisplayBox(txHash,
                accentColor: AppTheme.success),
            const SizedBox(height: 8),
            const Text(
              'View on Sepolia Etherscan: etherscan.io/tx/...',
              style:
                  TextStyle(fontSize: 11, color: AppTheme.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
