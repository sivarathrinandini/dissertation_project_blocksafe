import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'app_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Groq API config — key loaded from .env file (never commit .env to git)
// ─────────────────────────────────────────────────────────────────────────────
String get _groqApiKey => dotenv.env['GROQ_API_KEY'] ?? '';
const _groqApiUrl = 'https://api.groq.com/openai/v1/chat/completions';
const _groqModel = 'llama-3.3-70b-versatile';

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<_Msg> _messages = [];
  bool _isTyping = false;
  Map<String, dynamic> _cryptoData = {};
  bool _loadingCrypto = true;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _addBot(
      "Hi! I'm your Crypto & Blockchain AI Assistant powered by Groq (LLaMA 3.3).\n\n"
      "Ask me about:\n"
      "• Live crypto prices & market trends\n"
      "• Blockchain & ECDSA cryptography\n"
      "• Ethereum, smart contracts, Web3\n"
      "• How BlockSafe features work",
    );
    _fetchCrypto();
    _refreshTimer = Timer.periodic(const Duration(minutes: 2), (_) => _fetchCrypto());
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _refreshTimer?.cancel();
    super.dispose();
  }

  // ── Crypto data ────────────────────────────────────────────────────────────

  Future<void> _fetchCrypto() async {
    setState(() => _loadingCrypto = true);
    try {
      final res = await http.get(Uri.parse(
        'https://api.coingecko.com/api/v3/coins/markets'
        '?vs_currency=usd&order=market_cap_desc&per_page=10&page=1'
        '&sparkline=false&price_change_percentage=24h',
      ));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List;
        final map = <String, dynamic>{};
        for (final c in list) {
          map[c['id'] as String] = {
            'symbol': (c['symbol'] as String).toUpperCase(),
            'name': c['name'],
            'price': c['current_price'],
            'change24h': c['price_change_percentage_24h'] ?? 0.0,
            'image': c['image'],
          };
        }
        setState(() { _cryptoData = map; _loadingCrypto = false; });
      } else {
        setState(() => _loadingCrypto = false);
      }
    } catch (_) {
      setState(() => _loadingCrypto = false);
    }
  }

  // ── Groq API ───────────────────────────────────────────────────────────────

  Future<String> _askGroq(String userMsg) async {
    String system =
        'You are a cryptocurrency and blockchain expert assistant built into BlockSafe app. '
        'You specialise in Ethereum, smart contracts, ECDSA cryptography, Web3, and financial markets. '
        'Be concise, clear, and friendly. For investment topics, note you are not a financial advisor.';

    final needsCrypto = RegExp(
      r'crypto|bitcoin|btc|eth|ethereum|price|market|coin|xrp|bnb|sol|doge',
      caseSensitive: false,
    ).hasMatch(userMsg);

    if (needsCrypto && _cryptoData.isNotEmpty) {
      system += '\n\nLive prices (${DateFormat('MMM d, HH:mm').format(DateTime.now())} UTC):';
      _cryptoData.forEach((_, d) {
        system +=
            '\n${d['name']} (${d['symbol']}): \$${d['price']} | 24h: ${(d['change24h'] as num).toStringAsFixed(2)}%';
      });
    }

    final res = await http.post(
      Uri.parse(_groqApiUrl),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_groqApiKey',
      },
      body: jsonEncode({
        'model': _groqModel,
        'messages': [
          {'role': 'system', 'content': system},
          {'role': 'user', 'content': userMsg},
        ],
        'temperature': 0.7,
        'max_tokens': 800,
      }),
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return data['choices'][0]['message']['content'] as String;
    } else {
      final err = jsonDecode(res.body);
      throw Exception(err['error']?['message'] ?? res.body);
    }
  }

  // ── Message handling ───────────────────────────────────────────────────────

  void _addBot(String text) => _messages.add(_Msg(text: text, isUser: false));

  void _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _isTyping) return;
    _inputCtrl.clear();

    setState(() {
      _messages.add(_Msg(text: text, isUser: true));
      _isTyping = true;
    });
    _scrollToBottom();

    try {
      final reply = await _askGroq(text);
      setState(() { _isTyping = false; _addBot(reply); });
    } catch (e) {
      setState(() {
        _isTyping = false;
        _addBot('❌ ${e.toString().replaceFirst('Exception: ', '')}');
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 150), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width > 700;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          color: AppTheme.textPrimary,
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.smart_toy_rounded, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AI Assistant',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                Text('Groq · LLaMA 3.3',
                    style: TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
              ],
            ),
          ],
        ),
        elevation: 0,
        actions: [
          if (_loadingCrypto)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: SizedBox(
                width: 16, height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              color: AppTheme.primary,
              tooltip: 'Refresh prices',
              onPressed: _fetchCrypto,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 800 : double.infinity),
          child: Column(
            children: [
              // ── Ticker ──────────────────────────────────────────────────
              _CryptoTicker(data: _cryptoData, loading: _loadingCrypto),

              // ── Messages ────────────────────────────────────────────────
              Expanded(
                child: _messages.isEmpty
                    ? _EmptyState()
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: EdgeInsets.symmetric(
                          horizontal: isWide ? 32 : 16,
                          vertical: 16,
                        ),
                        itemCount: _messages.length,
                        itemBuilder: (_, i) => _messages[i],
                      ),
              ),

              // ── Typing indicator ─────────────────────────────────────
              if (_isTyping)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppTheme.primary),
                      ),
                      const SizedBox(width: 10),
                      Text('AI is thinking…',
                          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                    ],
                  ),
                ),

              // ── Input bar ────────────────────────────────────────────
              _InputBar(
                controller: _inputCtrl,
                onSend: _send,
                isWide: isWide,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Crypto Ticker
// ─────────────────────────────────────────────────────────────────────────────

class _CryptoTicker extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool loading;

  const _CryptoTicker({required this.data, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 86,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: loading
          ? Center(child: CircularProgressIndicator(color: AppTheme.primary, strokeWidth: 2))
          : data.isEmpty
              ? Center(child: Text('Price data unavailable',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)))
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: data.length,
                  itemBuilder: (_, i) {
                    final c = data.values.elementAt(i);
                    final up = (c['change24h'] as num) >= 0;
                    return Container(
                      width: 110,
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (c['image'] != null)
                                Image.network(c['image'], width: 14, height: 14,
                                    errorBuilder: (_, __, ___) =>
                                        Icon(Icons.currency_bitcoin, size: 14, color: AppTheme.primary))
                              else
                                Icon(Icons.currency_bitcoin, size: 14, color: AppTheme.primary),
                              const SizedBox(width: 4),
                              Text(c['symbol'],
                                  style: const TextStyle(
                                      fontSize: 11, fontWeight: FontWeight.w700)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '\$${_fmtPrice(c['price'] as num)}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${up ? '+' : ''}${(c['change24h'] as num).toStringAsFixed(2)}%',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: up ? AppTheme.success : AppTheme.error,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  String _fmtPrice(num p) =>
      p >= 1000 ? NumberFormat('#,##0.00').format(p) : p.toStringAsFixed(2);
}

// ─────────────────────────────────────────────────────────────────────────────
// Input Bar
// ─────────────────────────────────────────────────────────────────────────────

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isWide;

  const _InputBar({required this.controller, required this.onSend, required this.isWide});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 32 : 16,
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: (_) => onSend(),
              textInputAction: TextInputAction.send,
              maxLines: null,
              decoration: InputDecoration(
                hintText: 'Ask about crypto, blockchain, ECDSA…',
                hintStyle: TextStyle(color: AppTheme.textHint, fontSize: 14),
                filled: true,
                fillColor: AppTheme.background,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: AppTheme.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide(color: AppTheme.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: IconButton(
              icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              onPressed: onSend,
              tooltip: 'Send',
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Empty state
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.smart_toy_outlined, size: 64, color: AppTheme.textHint),
          const SizedBox(height: 16),
          Text('Ask me anything about crypto!',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 15)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Chat Message
// ─────────────────────────────────────────────────────────────────────────────

class _Msg extends StatelessWidget {
  final String text;
  final bool isUser;

  const _Msg({required this.text, required this.isUser});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[_avatar(), const SizedBox(width: 8)],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isUser ? AppTheme.primary : AppTheme.surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 18),
                ),
                border: isUser ? null : Border.all(color: AppTheme.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: SelectableText(
                text,
                style: TextStyle(
                  color: isUser ? Colors.white : AppTheme.textPrimary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ),
          if (isUser) ...[const SizedBox(width: 8), _avatar()],
        ],
      ),
    );
  }

  Widget _avatar() {
    return CircleAvatar(
      radius: 15,
      backgroundColor: isUser ? AppTheme.primary : AppTheme.primaryLight,
      child: Icon(
        isUser ? Icons.person_rounded : Icons.smart_toy_rounded,
        color: isUser ? Colors.white : AppTheme.primary,
        size: 16,
      ),
    );
  }
}
