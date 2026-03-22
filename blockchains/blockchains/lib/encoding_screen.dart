import 'package:flutter/material.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'dart:convert';
import 'app_theme.dart';

String _toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

class EncodingScreen extends StatefulWidget {
  const EncodingScreen({super.key});

  @override
  State<EncodingScreen> createState() => _EncodingScreenState();
}

class _EncodingScreenState extends State<EncodingScreen>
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
        title: const Text('Encoding Explorer'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: AppTheme.encodeColor,
          labelColor: AppTheme.encodeColor,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(icon: Icon(Icons.arrow_forward_rounded), text: 'Encode'),
            Tab(icon: Icon(Icons.arrow_back_rounded), text: 'Decode'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _EncodeTab(),
          _DecodeTab(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ENCODE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _EncodeTab extends StatefulWidget {
  const _EncodeTab();

  @override
  State<_EncodeTab> createState() => _EncodeTabState();
}

class _EncodeTabState extends State<_EncodeTab> {
  final _ctrl = TextEditingController(text: 'Hello, Blockchain!');

  String _hex = '';
  String _base64Out = '';
  String _sha256 = '';
  String _sha512 = '';
  String _json = '';
  List<int> _bytes = [];

  @override
  void initState() {
    super.initState();
    _compute(_ctrl.text);
  }

  void _compute(String text) {
    final bytes = utf8.encode(text);
    setState(() {
      _bytes = bytes;
      _hex = _toHex(bytes);
      _base64Out = base64Encode(bytes);
      _sha256 = crypto.sha256.convert(bytes).toString();
      _sha512 = crypto.sha512.convert(bytes).toString();
      _json = const JsonEncoder.withIndent('  ').convert({
        'text': text,
        'byteCount': bytes.length,
        'hex': _toHex(bytes),
        'base64': base64Encode(bytes),
        'sha256': crypto.sha256.convert(bytes).toString(),
      });
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.accentLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.accent.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    color: AppTheme.accent, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Type any text — all encodings update live. '
                    'This is exactly how blockchain encodes and stores data.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Input
          const Text('Input Text',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary)),
          const SizedBox(height: 6),
          TextField(
            controller: _ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Type anything to encode…',
            ),
            onChanged: _compute,
          ),
          if (_bytes.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${_bytes.length} bytes  •  UTF-8',
              style: const TextStyle(
                  fontSize: 11, color: AppTheme.textSecondary),
            ),
          ],
          const SizedBox(height: 20),

          // Results
          _EncodingCard(
            title: 'Hex Encoding',
            subtitle: 'How Ethereum stores addresses & transaction data',
            icon: Icons.tag_rounded,
            color: AppTheme.sendColor,
            value: _hex,
            explanation:
                'Every byte → 2 hex characters (0–9, a–f).\n'
                'Ethereum addresses = 20 bytes = 40 hex chars.',
          ),
          _EncodingCard(
            title: 'Base64 Encoding',
            subtitle: 'Used for binary data transfer in APIs',
            icon: Icons.transform_rounded,
            color: AppTheme.receiveColor,
            value: _base64Out,
            explanation:
                '3 bytes → 4 Base64 characters.\n'
                'Common in smart contract ABI data and API calls.',
          ),
          _EncodingCard(
            title: 'SHA-256 Hash',
            subtitle: 'Bitcoin mining, ECDSA signing, Merkle Trees',
            icon: Icons.fingerprint_rounded,
            color: AppTheme.encodeColor,
            value: _sha256,
            explanation:
                'One-way: any input → fixed 256-bit (32 byte) output.\n'
                'Change one character → completely different hash.\n'
                'Cannot be reversed — makes blockchain tamper-proof.',
          ),
          _EncodingCard(
            title: 'SHA-512 Hash',
            subtitle: 'Higher security — 512-bit output',
            icon: Icons.security_rounded,
            color: AppTheme.vaultColor,
            value: _sha512,
            explanation:
                'Same concept as SHA-256 but produces 64 bytes output.\n'
                'More collision resistant. Used in high-security systems.',
          ),
          _EncodingCard(
            title: 'JSON Encoding',
            subtitle: 'Smart contract ABI calls & transaction payloads',
            icon: Icons.data_object_rounded,
            color: AppTheme.primary,
            value: _json,
            explanation:
                'Smart contract function calls and transaction data\n'
                'are JSON-encoded before being sent to the blockchain.',
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// DECODE TAB
// ─────────────────────────────────────────────────────────────────────────────

class _DecodeTab extends StatefulWidget {
  const _DecodeTab();

  @override
  State<_DecodeTab> createState() => _DecodeTabState();
}

class _DecodeTabState extends State<_DecodeTab> {
  final _hexCtrl = TextEditingController();
  final _b64Ctrl = TextEditingController();

  String _hexDecoded = '';
  String _hexError = '';
  String _b64Decoded = '';
  String _b64Error = '';

  void _decodeHex(String hex) {
    hex = hex.trim().replaceFirst('0x', '');
    if (hex.isEmpty) {
      setState(() { _hexDecoded = ''; _hexError = ''; });
      return;
    }
    try {
      if (hex.length % 2 != 0) {
        setState(() { _hexError = 'Hex string must have even length'; _hexDecoded = ''; });
        return;
      }
      final bytes = <int>[];
      for (int i = 0; i < hex.length; i += 2) {
        bytes.add(int.parse(hex.substring(i, i + 2), radix: 16));
      }
      final decoded = utf8.decode(bytes, allowMalformed: true);
      setState(() { _hexDecoded = decoded; _hexError = ''; });
    } catch (e) {
      setState(() { _hexError = 'Invalid hex input'; _hexDecoded = ''; });
    }
  }

  void _decodeBase64(String b64) {
    if (b64.trim().isEmpty) {
      setState(() { _b64Decoded = ''; _b64Error = ''; });
      return;
    }
    try {
      final bytes = base64Decode(b64.trim());
      setState(() {
        _b64Decoded = utf8.decode(bytes, allowMalformed: true);
        _b64Error = '';
      });
    } catch (_) {
      setState(() { _b64Error = 'Invalid Base64 input'; _b64Decoded = ''; });
    }
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    _b64Ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hex Decoder
          _DecodeSection(
            title: 'Hex Decoder',
            subtitle: 'Convert hex back to text',
            icon: Icons.tag_rounded,
            color: AppTheme.sendColor,
            controller: _hexCtrl,
            hint: 'Paste hex string (e.g. 48656c6c6f)',
            onChanged: _decodeHex,
            decoded: _hexDecoded,
            error: _hexError,
          ),
          const SizedBox(height: 24),

          // Base64 Decoder
          _DecodeSection(
            title: 'Base64 Decoder',
            subtitle: 'Convert Base64 back to text',
            icon: Icons.transform_rounded,
            color: AppTheme.receiveColor,
            controller: _b64Ctrl,
            hint: 'Paste Base64 string (e.g. SGVsbG8=)',
            onChanged: _decodeBase64,
            decoded: _b64Decoded,
            error: _b64Error,
          ),
          const SizedBox(height: 24),

          // SHA note
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.warningLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                  color: AppTheme.warning.withValues(alpha: 0.4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.lock_rounded, color: AppTheme.warning, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'SHA-256 / SHA-512 hashes CANNOT be decoded. '
                    'They are one-way functions by design — this is what makes '
                    'blockchain cryptographically secure.',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Shared Widgets ────────────────────────────────────────────────────────────

class _EncodingCard extends StatelessWidget {
  final String title, subtitle, value, explanation;
  final IconData icon;
  final Color color;

  const _EncodingCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.explanation,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppTheme.radiusLg)),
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
                              fontWeight: FontWeight.w700,
                              fontSize: 14)),
                      Text(subtitle,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 11)),
                    ],
                  ),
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
                HexDisplayBox(value, accentColor: color),
                const SizedBox(height: 8),
                Text(
                  explanation,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                    fontStyle: FontStyle.italic,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DecodeSection extends StatelessWidget {
  final String title, subtitle, hint;
  final IconData icon;
  final Color color;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String decoded;
  final String error;

  const _DecodeSection({
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.icon,
    required this.color,
    required this.controller,
    required this.onChanged,
    required this.decoded,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppTheme.radiusLg)),
            ),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                    Text(subtitle,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: controller,
                  decoration: InputDecoration(hintText: hint),
                  onChanged: onChanged,
                ),
                if (error.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(error,
                      style: const TextStyle(
                          color: AppTheme.error, fontSize: 12)),
                ] else if (decoded.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('Decoded Text:',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary)),
                  const SizedBox(height: 4),
                  HexDisplayBox(decoded, accentColor: color),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
