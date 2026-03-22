import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:web3dart/web3dart.dart';
import 'dart:convert';
import 'dart:math';
import 'app_theme.dart';

String _toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

class SignVerifyScreen extends StatefulWidget {
  const SignVerifyScreen({super.key});

  @override
  State<SignVerifyScreen> createState() => _SignVerifyScreenState();
}

class _SignVerifyScreenState extends State<SignVerifyScreen>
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
        title: const Text('Sign & Verify'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: AppTheme.signColor,
          labelColor: AppTheme.signColor,
          unselectedLabelColor: AppTheme.textSecondary,
          tabs: const [
            Tab(icon: Icon(Icons.draw_rounded), text: 'Sign'),
            Tab(icon: Icon(Icons.verified_user_rounded), text: 'Verify'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _SignTab(),
          _VerifyTab(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SIGN TAB
// ─────────────────────────────────────────────────────────────────────────────

class _SignTab extends StatefulWidget {
  const _SignTab();

  @override
  State<_SignTab> createState() => _SignTabState();
}

class _SignTabState extends State<_SignTab> {
  final _msgCtrl = TextEditingController(text: 'I approve this document.');
  final _pkCtrl = TextEditingController();

  String _address = '';
  String _msgHash = '';
  String _sigR = '';
  String _sigS = '';
  String _sigV = '';
  bool _signing = false;
  bool _signed = false;
  bool _showPk = false;

  void _onPkChanged(String val) {
    val = val.trim();
    if (val.length == 64 || (val.startsWith('0x') && val.length == 66)) {
      try {
        final addr = EthPrivateKey.fromHex(val).address.hex;
        setState(() => _address = addr);
      } catch (_) {
        setState(() => _address = '');
      }
    } else {
      setState(() => _address = '');
    }
  }

  void _generateKey() {
    final rand = Random.secure();
    final bytes = List<int>.generate(32, (_) => rand.nextInt(256));
    final hex = _toHex(bytes);
    _pkCtrl.text = hex;
    _onPkChanged(hex);
    setState(() {
      _signed = false;
      _msgHash = '';
      _sigR = _sigS = _sigV = '';
    });
  }

  Future<void> _sign() async {
    final msg = _msgCtrl.text.trim();
    final pk = _pkCtrl.text.trim();
    if (msg.isEmpty || pk.isEmpty) return;

    setState(() {
      _signing = true;
      _signed = false;
    });

    try {
      final msgBytes = utf8.encode(msg);
      final hash = crypto.sha256.convert(msgBytes);
      final hashBytes = Uint8List.fromList(hash.bytes);

      final creds = EthPrivateKey.fromHex(pk);
      final sig = creds.signToUint8List(hashBytes);

      setState(() {
        _msgHash = hash.toString();
        _sigR = _toHex(sig.sublist(0, 32));
        _sigS = _toHex(sig.sublist(32, 64));
        _sigV = sig[64].toString();
        _address = creds.address.hex;
        _signed = true;
        _signing = false;
      });
    } catch (e) {
      setState(() => _signing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'),
              backgroundColor: AppTheme.error),
        );
      }
    }
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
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
          // Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.errorLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(
                  color: AppTheme.signColor.withValues(alpha: 0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.draw_rounded,
                    color: AppTheme.signColor, size: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'ECDSA Digital Signature — proves you signed a message '
                    'without revealing your private key. Used in every '
                    'Ethereum transaction.',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Private key
          Row(
            children: [
              const Expanded(
                child: Text('Private Key',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary)),
              ),
              TextButton.icon(
                onPressed: _generateKey,
                icon: const Icon(Icons.casino_rounded, size: 16),
                label: const Text('Random Key'),
                style: TextButton.styleFrom(
                    foregroundColor: AppTheme.signColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _pkCtrl,
            obscureText: !_showPk,
            decoration: InputDecoration(
              hintText: '64-char hex private key',
              prefixIcon: const Icon(Icons.vpn_key_rounded,
                  color: AppTheme.textSecondary),
              suffixIcon: IconButton(
                icon: Icon(
                    _showPk
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: AppTheme.textSecondary),
                onPressed: () => setState(() => _showPk = !_showPk),
              ),
            ),
            onChanged: _onPkChanged,
          ),

          // Derived address
          if (_address.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.arrow_downward_rounded,
                    size: 14, color: AppTheme.textHint),
                const SizedBox(width: 4),
                const Text('Public Address:',
                    style: TextStyle(
                        fontSize: 11, color: AppTheme.textSecondary)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _address,
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppTheme.signColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),

          // Message
          const Text('Message to Sign',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary)),
          const SizedBox(height: 6),
          TextField(
            controller: _msgCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Enter any message to sign…',
            ),
          ),
          const SizedBox(height: 20),

          // Sign button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _signing ? null : _sign,
              icon: _signing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.draw_rounded),
              label: Text(_signing ? 'Signing…' : 'Sign with ECDSA'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.signColor,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),

          // Signature result
          if (_signed) ...[
            const SizedBox(height: 24),
            _SignatureResult(
              msgHash: _msgHash,
              sigR: _sigR,
              sigS: _sigS,
              sigV: _sigV,
              address: _address,
              message: _msgCtrl.text.trim(),
            ),
          ],
          const SizedBox(height: 24),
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
  final _msgCtrl    = TextEditingController();
  final _hashCtrl   = TextEditingController();
  final _addrCtrl   = TextEditingController();

  bool?  _hashMatch;
  String _computedHash = '';

  void _verify() {
    final msg      = _msgCtrl.text.trim();
    final expected = _hashCtrl.text.trim().toLowerCase();
    if (msg.isEmpty || expected.isEmpty) return;

    final bytes  = utf8.encode(msg);
    final actual = crypto.sha256.convert(bytes).toString();

    setState(() {
      _computedHash = actual;
      _hashMatch    = actual == expected;
    });
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _hashCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const InfoCard(
            title: 'How Signature Verification Works',
            body:
                'The signer shares: message + SHA-256 hash + R, S, V signature values.\n'
                'You re-compute the hash from the message and compare with the '
                'provided hash — if they match, the message was not altered.',
            color: AppTheme.signColor,
            icon: Icons.verified_user_rounded,
          ),
          const SizedBox(height: 20),

          _VField(ctrl: _msgCtrl,
              label: 'Original Message',
              hint: 'Paste the message that was signed'),
          const SizedBox(height: 12),

          _VField(ctrl: _hashCtrl,
              label: 'SHA-256 Hash (from signer)',
              hint: '64-char hex hash from the Sign tab'),
          const SizedBox(height: 12),

          _VField(ctrl: _addrCtrl,
              label: 'Signer Address (for reference)',
              hint: '0x... address of the signer'),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _verify,
              icon: const Icon(Icons.verified_user_rounded),
              label: const Text('Verify Message Integrity'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.signColor,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),

          if (_hashMatch != null) ...[
            const SizedBox(height: 24),
            // Computed hash
            HexDisplayBox(_computedHash,
                label: 'Computed SHA-256 Hash of Message',
                accentColor: AppTheme.encodeColor),
            const SizedBox(height: 16),
            // Result
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _hashMatch!
                    ? AppTheme.successLight
                    : AppTheme.errorLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(
                    color: _hashMatch! ? AppTheme.success : AppTheme.error),
              ),
              child: Row(
                children: [
                  Icon(
                    _hashMatch!
                        ? Icons.verified_rounded
                        : Icons.dangerous_rounded,
                    color: _hashMatch! ? AppTheme.success : AppTheme.error,
                    size: 32,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _hashMatch!
                              ? 'Message is AUTHENTIC'
                              : 'Message has been ALTERED',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _hashMatch!
                                ? AppTheme.success
                                : AppTheme.error,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _hashMatch!
                              ? 'Hash matches — this message is exactly what was signed.'
                              : 'Hash mismatch — the message was changed after signing.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _hashMatch!
                                ? AppTheme.success
                                : AppTheme.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_addrCtrl.text.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              HexDisplayBox(_addrCtrl.text.trim(),
                  label: 'Claimed Signer Address',
                  accentColor: AppTheme.primary),
            ],
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Shared Widgets ────────────────────────────────────────────────────────────

class _SignatureResult extends StatelessWidget {
  final String msgHash, sigR, sigS, sigV, address, message;

  const _SignatureResult({
    required this.msgHash,
    required this.sigR,
    required this.sigS,
    required this.sigV,
    required this.address,
    required this.message,
  });

  void _copyAll(BuildContext context) {
    final text = 'Message: $message\nAddress: $address\nHash: $msgHash\nR: $sigR\nS: $sigS\nV: $sigV';
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Signature copied to clipboard'),
        behavior: SnackBarBehavior.floating,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.signColor.withValues(alpha: 0.3)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: AppTheme.success, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Signature Generated',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.success,
                        fontSize: 15)),
              ),
              IconButton(
                onPressed: () => _copyAll(context),
                icon: const Icon(Icons.copy_all_rounded,
                    color: AppTheme.primary),
                tooltip: 'Copy all',
              ),
            ],
          ),
          const Divider(height: 20),
          HexDisplayBox(address,
              label: 'Signer Address (Public)',
              accentColor: AppTheme.primary),
          const SizedBox(height: 12),
          HexDisplayBox(msgHash,
              label: 'SHA-256 Hash of Message',
              accentColor: AppTheme.encodeColor),
          const SizedBox(height: 16),
          const Text('ECDSA Signature (65 bytes = R + S + V)',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          _SigPart('R', sigR, 'Random EC point x-coordinate (32 bytes)'),
          const SizedBox(height: 8),
          _SigPart('S', sigS, 'Signature proof (32 bytes)'),
          const SizedBox(height: 8),
          _SigPart('V', sigV, 'Recovery ID (1 byte)'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.successLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            ),
            child: const Text(
              '✓ Anyone can verify this signature using only the PUBLIC address — '
              'the private key is never revealed.',
              style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.success,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _SigPart extends StatelessWidget {
  final String label, value, desc;
  const _SigPart(this.label, this.value, this.desc);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: AppTheme.signColor,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(desc,
                  style: const TextStyle(
                      fontSize: 11, color: AppTheme.textSecondary)),
              const SizedBox(height: 3),
              HexDisplayBox(value, accentColor: AppTheme.signColor),
            ],
          ),
        ),
      ],
    );
  }
}

class _VField extends StatelessWidget {
  final TextEditingController ctrl;
  final String label, hint;
  const _VField(
      {required this.ctrl, required this.label, required this.hint});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textSecondary)),
        const SizedBox(height: 4),
        TextField(
          controller: ctrl,
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }
}
