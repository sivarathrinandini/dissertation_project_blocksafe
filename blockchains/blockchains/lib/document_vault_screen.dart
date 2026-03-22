import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;
import 'package:web3dart/web3dart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'app_theme.dart';

const _rpcUrl =
    'https://sepolia.infura.io/v3/5af4dc1c7bc24f779ae4843a44569c03';
const _chainId = 11155111;

class DocumentVaultScreen extends StatefulWidget {
  const DocumentVaultScreen({super.key});

  @override
  State<DocumentVaultScreen> createState() => _DocumentVaultScreenState();
}

class _DocumentVaultScreenState extends State<DocumentVaultScreen>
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
        title: const Text('Document Vault'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: AppTheme.vaultColor,
          labelColor: AppTheme.vaultColor,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(icon: Icon(Icons.fingerprint_rounded), text: 'Hash & Store'),
            Tab(icon: Icon(Icons.verified_rounded), text: 'Verify'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _HashStoreTab(),
          _VerifyTab(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HASH & STORE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _HashStoreTab extends StatefulWidget {
  const _HashStoreTab();

  @override
  State<_HashStoreTab> createState() => _HashStoreTabState();
}

class _HashStoreTabState extends State<_HashStoreTab> {
  final _docCtrl = TextEditingController();
  final _pkCtrl = TextEditingController();
  String _hash = '';
  bool _storing = false;
  String _status = '';
  String _txHash = '';
  bool _success = false;

  void _computeHash() {
    final text = _docCtrl.text.trim();
    if (text.isEmpty) return;
    final bytes = utf8.encode(text);
    final digest = crypto.sha256.convert(bytes);
    setState(() => _hash = digest.toString());
  }

  Future<void> _storeOnChain() async {
    if (_hash.isEmpty) {
      _computeHash();
      return;
    }
    if (_pkCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your private key first')),
      );
      return;
    }

    setState(() {
      _storing = true;
      _status = 'Storing hash on Sepolia blockchain…';
      _txHash = '';
      _success = false;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('sepolia_private_key', _pkCtrl.text.trim());

      final client = Web3Client(_rpcUrl, http.Client());
      final creds = EthPrivateKey.fromHex(_pkCtrl.text.trim());

      // Encode the hash as transaction data (memo/input data)
      final hashBytes = utf8.encode(_hash);
      final data = Uint8List.fromList(hashBytes);

      // Send a 0 ETH transaction to yourself with hash as data
      final myAddress = creds.address;
      final gasPrice = await client.getGasPrice();
      final gasEstimate = await client.estimateGas(
        sender: myAddress,
        to: myAddress,
        data: data,
      );

      final txHash = await client.sendTransaction(
        creds,
        Transaction(
          to: myAddress,
          value: EtherAmount.zero(),
          gasPrice: gasPrice,
          maxGas: gasEstimate.toInt() + 5000,
          data: data,
        ),
        chainId: _chainId,
      );

      await client.dispose();

      // Save locally too
      final saved = prefs.getStringList('vault_hashes') ?? [];
      saved.add(jsonEncode({
        'hash': _hash,
        'preview': _docCtrl.text.trim().substring(
            0, _docCtrl.text.trim().length.clamp(0, 60)),
        'txHash': txHash,
        'timestamp': DateTime.now().toIso8601String(),
      }));
      await prefs.setStringList('vault_hashes', saved);

      setState(() {
        _txHash = txHash;
        _success = true;
        _status = 'Hash stored on blockchain!';
        _storing = false;
      });
    } catch (e) {
      setState(() {
        _status = 'Error: ${e.toString().replaceFirst('Exception: ', '')}';
        _storing = false;
        _success = false;
      });
    }
  }

  @override
  void dispose() {
    _docCtrl.dispose();
    _pkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Explanation banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
              ),
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            ),
            child: const Row(
              children: [
                Icon(Icons.shield_rounded, color: Colors.white, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tamper-Proof Document Proof',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                      SizedBox(height: 3),
                      Text(
                          'SHA-256 hash of your document is stored permanently on Sepolia blockchain. '
                          'Anyone can verify it later — proving the document was not altered.',
                          style: TextStyle(
                              color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Step 1
          _StepHeader(step: 1, title: 'Enter Your Document / Data',
              color: AppTheme.vaultColor),
          const SizedBox(height: 8),
          TextField(
            controller: _docCtrl,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText:
                  'Type or paste your document content here…\n\n'
                  'E.g. certificate details, contract terms, medical record, etc.',
            ),
            onChanged: (_) => setState(() => _hash = ''),
          ),
          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _computeHash,
              icon: const Icon(Icons.tag_rounded),
              label: const Text('Compute SHA-256 Hash'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.vaultColor,
                side: const BorderSide(color: AppTheme.vaultColor),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),

          // Hash output
          if (_hash.isNotEmpty) ...[
            const SizedBox(height: 20),
            _StepHeader(step: 2, title: 'SHA-256 Hash (32 bytes = 64 hex chars)',
                color: AppTheme.vaultColor),
            const SizedBox(height: 8),
            HexDisplayBox(_hash,
                accentColor: AppTheme.vaultColor,
                label: 'This is your document\'s digital fingerprint'),
            const SizedBox(height: 8),
            const Text(
              'Even a single character change in the document will produce a completely different hash.',
              style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                  fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 24),

            _StepHeader(step: 3, title: 'Store Hash on Blockchain',
                color: AppTheme.vaultColor),
            const SizedBox(height: 8),
            TextField(
              controller: _pkCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                hintText: 'Your Sepolia private key',
                prefixIcon: Icon(Icons.vpn_key_rounded,
                    color: AppTheme.textSecondary),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              '🔒 Key stored locally. Hash is sent as transaction data on Sepolia.',
              style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _storing ? null : _storeOnChain,
                icon: _storing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.cloud_upload_rounded),
                label: Text(_storing
                    ? 'Storing on blockchain…'
                    : 'Store Hash on Sepolia'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.vaultColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],

          // Status
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 20),
            _VaultStatus(
                status: _status,
                txHash: _txHash,
                success: _success),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// VERIFY TAB
// ─────────────────────────────────────────────────────────────────────────────

class _VerifyTab extends StatefulWidget {
  const _VerifyTab();

  @override
  State<_VerifyTab> createState() => _VerifyTabState();
}

class _VerifyTabState extends State<_VerifyTab> {
  final _docCtrl = TextEditingController();
  final _hashCtrl = TextEditingController();
  bool? _match;

  void _verify() {
    final text = _docCtrl.text.trim();
    final expected = _hashCtrl.text.trim().toLowerCase();
    if (text.isEmpty || expected.isEmpty) return;

    final bytes = utf8.encode(text);
    final actual = crypto.sha256.convert(bytes).toString();

    setState(() => _match = actual == expected);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const InfoCard(
            title: 'How Verification Works',
            body:
                'Paste the original document and the stored hash. '
                'We recompute the SHA-256 hash and compare — if they match, '
                'the document is authentic and unmodified.',
            color: AppTheme.vaultColor,
            icon: Icons.verified_rounded,
          ),
          const SizedBox(height: 24),

          const Text('Original Document',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary)),
          const SizedBox(height: 6),
          TextField(
            controller: _docCtrl,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Paste the document content to verify…',
            ),
          ),
          const SizedBox(height: 16),

          const Text('Stored Hash (from blockchain)',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary)),
          const SizedBox(height: 6),
          TextField(
            controller: _hashCtrl,
            decoration: InputDecoration(
              hintText: 'Paste the SHA-256 hash…',
              prefixIcon: const Icon(Icons.tag_rounded,
                  color: AppTheme.textSecondary),
              suffixIcon: IconButton(
                icon: const Icon(Icons.paste_rounded,
                    color: AppTheme.primary),
                onPressed: () async {
                  final d = await Clipboard.getData('text/plain');
                  if (d?.text != null) _hashCtrl.text = d!.text!;
                },
              ),
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _verify,
              icon: const Icon(Icons.verified_user_rounded),
              label: const Text('Verify Document'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.vaultColor,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),

          if (_match != null) ...[
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color:
                    _match! ? AppTheme.successLight : AppTheme.errorLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(
                    color: _match! ? AppTheme.success : AppTheme.error),
              ),
              child: Column(
                children: [
                  Icon(
                    _match!
                        ? Icons.verified_rounded
                        : Icons.dangerous_rounded,
                    size: 48,
                    color: _match! ? AppTheme.success : AppTheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _match!
                        ? 'Document is AUTHENTIC'
                        : 'Document has been MODIFIED',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color:
                          _match! ? AppTheme.success : AppTheme.error,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _match!
                        ? 'The SHA-256 hash matches. This document is identical to the one stored on blockchain.'
                        : 'The hashes do not match. This document has been altered since it was stored.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: _match!
                          ? AppTheme.success
                          : AppTheme.error,
                    ),
                  ),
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

class _StepHeader extends StatelessWidget {
  final int step;
  final String title;
  final Color color;

  const _StepHeader(
      {required this.step, required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: color,
          child: Text('$step',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              )),
        ),
      ],
    );
  }
}

class _VaultStatus extends StatelessWidget {
  final String status;
  final String txHash;
  final bool success;

  const _VaultStatus(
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
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(status,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color:
                            success ? AppTheme.success : AppTheme.error,
                        fontSize: 14)),
              ),
            ],
          ),
          if (txHash.isNotEmpty) ...[
            const SizedBox(height: 12),
            HexDisplayBox(txHash,
                label: 'Transaction Hash (Sepolia)',
                accentColor: AppTheme.vaultColor),
          ],
        ],
      ),
    );
  }
}
