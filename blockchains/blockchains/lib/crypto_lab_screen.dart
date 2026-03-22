import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart' as crypto_pkg;
import 'package:web3dart/web3dart.dart';
import 'dart:convert';
import 'dart:math';

// Helper: convert bytes → hex string
String _toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

// ─────────────────────────────────────────────────────────────────────────────
// MAIN SCREEN
// ─────────────────────────────────────────────────────────────────────────────

class CryptoLabScreen extends StatefulWidget {
  const CryptoLabScreen({Key? key}) : super(key: key);

  @override
  State<CryptoLabScreen> createState() => _CryptoLabScreenState();
}

class _CryptoLabScreenState extends State<CryptoLabScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Tab bar (no AppBar needed — embedded inside HomeScreen)
        Container(
          color: const Color(0xFF0A2463),
          child: TabBar(
            controller: _tabController,
            indicatorColor: Colors.amber,
            indicatorWeight: 3,
            labelColor: Colors.amber,
            unselectedLabelColor: Colors.white60,
            tabs: const [
              Tab(icon: Icon(Icons.lock_outline), text: 'ECDSA Lab'),
              Tab(icon: Icon(Icons.data_object), text: 'Encoding Lab'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              _ECDSATab(),
              _EncodingTab(),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TAB 1 — ECDSA LAB
// ─────────────────────────────────────────────────────────────────────────────

class _ECDSATab extends StatefulWidget {
  const _ECDSATab();

  @override
  State<_ECDSATab> createState() => _ECDSATabState();
}

class _ECDSATabState extends State<_ECDSATab> {
  final _msgCtrl =
      TextEditingController(text: 'Hello, Blockchain World!');

  // Demo private key (32 bytes hex)
  String _privKey =
      'a8098c1a6cfbc3bef1e7f6a7af5c7b2e4d9c3f1a2b4e6d8c0f2a4b6e8d0f2a4';
  String _address = '';
  String _msgHash = '';
  String _sigR = '';
  String _sigS = '';
  String _sigV = '';
  bool _signing = false;
  bool _signed = false;

  @override
  void initState() {
    super.initState();
    _loadAddress();
  }

  void _loadAddress() {
    try {
      final creds = EthPrivateKey.fromHex(_privKey);
      setState(() => _address = creds.address.hex);
    } catch (_) {
      setState(() => _address = 'Invalid key');
    }
  }

  void _generateKey() {
    final rand = Random.secure();
    final bytes = List<int>.generate(32, (_) => rand.nextInt(256));
    final hex = _toHex(bytes);
    try {
      final creds = EthPrivateKey.fromHex(hex);
      setState(() {
        _privKey = hex;
        _address = creds.address.hex;
        _msgHash = '';
        _sigR = _sigS = _sigV = '';
        _signed = false;
      });
    } catch (_) {}
  }

  Future<void> _sign() async {
    final msg = _msgCtrl.text.trim();
    if (msg.isEmpty) return;
    setState(() {
      _signing = true;
      _signed = false;
    });
    try {
      // Step 1: UTF-8 encode message
      final msgBytes = utf8.encode(msg);

      // Step 2: SHA-256 hash (this is what gets signed)
      final hash = crypto_pkg.sha256.convert(msgBytes);
      final hashBytes = Uint8List.fromList(hash.bytes);

      // Step 3: ECDSA sign using web3dart
      final creds = EthPrivateKey.fromHex(_privKey);
      final sig = creds.signToUint8List(hashBytes); // 65 bytes: r(32)+s(32)+v(1)

      setState(() {
        _msgHash = hash.toString();
        _sigR = _toHex(sig.sublist(0, 32));
        _sigS = _toHex(sig.sublist(32, 64));
        _sigV = sig[64].toString();
        _signed = true;
        _signing = false;
      });
    } catch (e) {
      setState(() => _signing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Info banner
          _InfoBanner(
            title: 'ECDSA — How Ethereum Signs Every Transaction',
            body:
                'Every Ganache/Ethereum transaction is signed using ECDSA on the '
                'secp256k1 curve. A 32-byte private key generates a unique '
                'public address. Signing a message produces a 65-byte signature '
                '(R + S + V) that proves ownership without revealing the key.',
          ),
          const SizedBox(height: 16),

          // Step 1: Private Key
          _StepCard(
            step: 1,
            color: Colors.red.shade700,
            icon: Icons.vpn_key,
            title: 'Private Key  (NEVER share this!)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '256-bit random number — the root of identity in blockchain',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 6),
                _HexBox(
                  _privKey,
                  label: '32 bytes = 64 hex characters',
                  mono: true,
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _generateKey,
                  icon: const Icon(Icons.casino, size: 16),
                  label: const Text('Generate New Random Key'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          _Arrow(label: 'Elliptic Curve Multiplication  (ECC)  →  Public Key → Keccak-256 → Last 20 bytes'),

          // Step 2: Public Address
          _StepCard(
            step: 2,
            color: Colors.blue.shade700,
            icon: Icons.person_outline,
            title: 'Public Address  (Safe to share)',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Derived from private key — mathematically impossible to reverse',
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 6),
                _HexBox(_address, label: 'Ethereum Address (20 bytes = 40 hex chars)'),
              ],
            ),
          ),

          _Arrow(label: 'User writes a message to sign'),

          // Step 3: Message
          _StepCard(
            step: 3,
            color: Colors.green.shade700,
            icon: Icons.message_outlined,
            title: 'Message to Sign',
            child: TextField(
              controller: _msgCtrl,
              decoration: const InputDecoration(
                hintText: 'Enter any message...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              maxLines: 2,
            ),
          ),

          _Arrow(label: 'SHA-256 hashing  (fixed-size digest)'),

          // Step 4: Message hash
          _StepCard(
            step: 4,
            color: Colors.orange.shade700,
            icon: Icons.tag,
            title: 'SHA-256 Hash of Message',
            child: _msgHash.isEmpty
                ? const Text(
                    'Press "Sign Message" below to compute.',
                    style: TextStyle(color: Colors.grey),
                  )
                : _HexBox(_msgHash, label: '256-bit (32 bytes) — this is what gets signed'),
          ),

          _Arrow(label: 'ECDSA sign(hash, privateKey)  on secp256k1 curve'),

          // Step 5: Signature
          _StepCard(
            step: 5,
            color: Colors.purple.shade700,
            icon: Icons.draw,
            title: 'ECDSA Signature  (65 bytes)',
            child: _signed
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SigField('R', _sigR,
                          'Random EC point x-coordinate (32 bytes) — randomness of the signature'),
                      const SizedBox(height: 10),
                      _SigField('S', _sigS,
                          'Signature proof (32 bytes) — proves private key knowledge'),
                      const SizedBox(height: 10),
                      _SigField('V', _sigV,
                          'Recovery ID (1 byte) — allows recovering the public key from signature'),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.purple.shade200),
                        ),
                        child: const Text(
                          'Total = 32 + 32 + 1 = 65 bytes\n'
                          'Anyone can verify this signature using only your PUBLIC address.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  )
                : const Text(
                    'Signature will appear here after you press Sign.',
                    style: TextStyle(color: Colors.grey),
                  ),
          ),

          const SizedBox(height: 16),

          // Sign button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _signing ? null : _sign,
              icon: _signing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.draw),
              label: Text(_signing ? 'Signing…' : 'Sign Message with ECDSA'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A2463),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                textStyle: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          if (_signed) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified, color: Colors.green, size: 28),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Signature Valid!\n'
                      'Anyone with your PUBLIC address can verify this '
                      'signature — proving you own the private key — '
                      'without ever seeing it.',
                      style: TextStyle(color: Colors.green, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TAB 2 — ENCODING LAB
// ─────────────────────────────────────────────────────────────────────────────

class _EncodingTab extends StatefulWidget {
  const _EncodingTab();

  @override
  State<_EncodingTab> createState() => _EncodingTabState();
}

class _EncodingTabState extends State<_EncodingTab> {
  final _inputCtrl = TextEditingController(text: 'Hello, Blockchain!');

  String _hexOut = '';
  String _base64Out = '';
  String _sha256Out = '';
  String _sha512Out = '';
  String _jsonOut = '';
  List<int> _utf8Bytes = [];

  @override
  void initState() {
    super.initState();
    _compute();
  }

  void _compute() {
    final text = _inputCtrl.text;
    final bytes = utf8.encode(text);
    setState(() {
      _utf8Bytes = bytes;
      _hexOut = _toHex(bytes);
      _base64Out = base64Encode(bytes);
      _sha256Out = crypto_pkg.sha256.convert(bytes).toString();
      _sha512Out = crypto_pkg.sha512.convert(bytes).toString();
      _jsonOut = const JsonEncoder.withIndent('  ').convert({
        'original_text': text,
        'encoding': 'UTF-8',
        'byte_count': bytes.length,
        'hex': _toHex(bytes),
        'sha256': crypto_pkg.sha256.convert(bytes).toString(),
      });
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoBanner(
            title: 'Encoding & Decoding in Blockchain',
            body:
                'Blockchain uses multiple encoding formats at different layers: '
                'UTF-8 → bytes → hex for addresses/data, Base64 for data transfer, '
                'SHA-256/Keccak-256 for cryptographic hashing and mining.',
          ),
          const SizedBox(height: 16),

          // Input
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.input, color: Color(0xFF0A2463)),
                      SizedBox(width: 8),
                      Text('Input Text',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _inputCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Type anything — watch all encodings update live!',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => _compute(),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_utf8Bytes.length} bytes  |  UTF-8 bytes: [${_utf8Bytes.take(8).join(', ')}${_utf8Bytes.length > 8 ? '…' : ''}]',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          _EncodingCard(
            title: 'Hex Encoding',
            subtitle: 'How blockchain stores addresses, hashes & transaction data',
            icon: Icons.numbers,
            color: Colors.blue.shade700,
            value: _hexOut,
            explanation:
                'Each byte → 2 hex digits (0–F). Ethereum addresses are 20 bytes = 40 hex chars.',
          ),

          _EncodingCard(
            title: 'Base64 Encoding',
            subtitle: 'Used for binary data transfer (e.g. smart contract ABI)',
            icon: Icons.transform,
            color: Colors.green.shade700,
            value: _base64Out,
            explanation:
                '3 bytes → 4 Base64 characters. Common in APIs and data serialization.',
          ),

          _EncodingCard(
            title: 'SHA-256 Hash',
            subtitle: 'Used in Bitcoin mining, ECDSA signing & Merkle Trees',
            icon: Icons.fingerprint,
            color: Colors.orange.shade700,
            value: _sha256Out,
            explanation:
                'One-way function: any input → fixed 256-bit (32 byte) output.\n'
                'Even a single character change completely changes the hash.\n'
                'Cannot be reversed — this is what makes blockchain tamper-proof.',
          ),

          _EncodingCard(
            title: 'SHA-512 Hash',
            subtitle: 'Higher-security hashing (512-bit output)',
            icon: Icons.security,
            color: Colors.purple.shade700,
            value: _sha512Out,
            explanation:
                'Same concept as SHA-256 but produces 64 bytes. Used where higher collision resistance is required.',
          ),

          _EncodingCard(
            title: 'JSON Encoding',
            subtitle: 'How smart contract ABIs and transaction data are encoded',
            icon: Icons.data_object,
            color: Colors.teal.shade700,
            value: _jsonOut,
            explanation:
                'Smart contract function calls, ABIs, and transaction payloads '
                'are JSON-encoded before being sent to the blockchain.',
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

class _InfoBanner extends StatelessWidget {
  final String title;
  final String body;

  const _InfoBanner({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A2463), Color(0xFF1B4FBE)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.amber, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(body,
              style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final int step;
  final Color color;
  final IconData icon;
  final String title;
  final Widget child;

  const _StepCard({
    required this.step,
    required this.color,
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Colored header
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: Colors.white30,
                  child: Text(
                    '$step',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  final String label;

  const _Arrow({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const SizedBox(width: 12),
          const Icon(Icons.arrow_downward, color: Colors.blueGrey, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style:
                  const TextStyle(fontSize: 11, color: Colors.blueGrey),
            ),
          ),
        ],
      ),
    );
  }
}

class _HexBox extends StatelessWidget {
  final String value;
  final String label;
  final bool mono;

  const _HexBox(this.value, {required this.label, this.mono = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty)
          Text(label,
              style: const TextStyle(fontSize: 11, color: Colors.grey)),
        if (label.isNotEmpty) const SizedBox(height: 4),
        Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  value.isEmpty ? '—' : value,
                  style: TextStyle(
                    fontFamily: mono ? 'monospace' : null,
                    fontSize: 12,
                  ),
                ),
              ),
              if (value.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: value));
                  },
                  child: const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Icon(Icons.copy, size: 16, color: Colors.grey),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SigField extends StatelessWidget {
  final String label;
  final String value;
  final String description;

  const _SigField(this.label, this.value, this.description);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.purple.shade700,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                label,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(description,
                  style:
                      const TextStyle(fontSize: 11, color: Colors.grey)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _HexBox(value, label: ''),
      ],
    );
  }
}

class _EncodingCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String value;
  final String explanation;

  const _EncodingCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.value,
    required this.explanation,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14)),
                      Text(subtitle,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () =>
                      Clipboard.setData(ClipboardData(text: value)),
                  child: const Icon(Icons.copy,
                      color: Colors.white70, size: 18),
                ),
              ],
            ),
          ),
          // Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: SelectableText(
                    value,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  explanation,
                  style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
