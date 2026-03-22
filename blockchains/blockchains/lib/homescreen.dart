import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_theme.dart';
import 'wallet_provider.dart';
import 'send_receive_screen.dart';
import 'document_vault_screen.dart';
import 'encoding_screen.dart';
import 'sign_verify_screen.dart';
import 'Cryptoassitanthome.dart' as ai;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const _DashboardTab(),
    const SendReceiveScreen(),
    const DocumentVaultScreen(),
    const EncodingScreen(),
    const SignVerifyScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: _BottomNav(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}

// ── Bottom Navigation ─────────────────────────────────────────────────────────

class _BottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _BottomNav({required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(icon: Icons.home_rounded, label: 'Home',
                  selected: currentIndex == 0, onTap: () => onTap(0)),
              _NavItem(icon: Icons.swap_horiz_rounded, label: 'Send',
                  selected: currentIndex == 1, onTap: () => onTap(1)),
              _NavItem(icon: Icons.shield_rounded, label: 'Vault',
                  selected: currentIndex == 2, onTap: () => onTap(2),
                  color: AppTheme.vaultColor),
              _NavItem(icon: Icons.code_rounded, label: 'Encode',
                  selected: currentIndex == 3, onTap: () => onTap(3),
                  color: AppTheme.encodeColor),
              _NavItem(icon: Icons.draw_rounded, label: 'Sign',
                  selected: currentIndex == 4, onTap: () => onTap(4),
                  color: AppTheme.signColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = color ?? AppTheme.primary;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 22,
                color: selected ? activeColor : AppTheme.textHint),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w400,
                color: selected ? activeColor : AppTheme.textHint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Dashboard Tab ─────────────────────────────────────────────────────────────

class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Consumer<WalletProvider>(
          builder: (context, wallet, _) {
            return CustomScrollView(
              slivers: [
                // ── App Bar ───────────────────────────────────────────────
                SliverToBoxAdapter(
                  child: _DashboardAppBar(),
                ),

                // ── Wallet Card ───────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: _WalletCard(wallet: wallet),
                  ),
                ),

                // ── Quick Actions ─────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: _QuickActions(),
                  ),
                ),

                // ── Feature Cards ─────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: _FeatureCards(),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 32),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _DashboardAppBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          // Logo + title
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.shield_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Text('BlockSafe',
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              )),
          const Spacer(),
          // AI Chat button
          Builder(builder: (ctx) => IconButton(
            onPressed: () => Navigator.push(
              ctx,
              MaterialPageRoute(
                  builder: (_) => const ai.ChatbotScreen()),
            ),
            icon: const Icon(Icons.smart_toy_outlined),
            color: AppTheme.primary,
            tooltip: 'AI Assistant',
          )),
          // Notifications
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
            color: AppTheme.textSecondary,
          ),
        ],
      ),
    );
  }
}

// ── Wallet Card ───────────────────────────────────────────────────────────────

class _WalletCard extends StatefulWidget {
  final WalletProvider wallet;
  const _WalletCard({required this.wallet});

  @override
  State<_WalletCard> createState() => _WalletCardState();
}

class _WalletCardState extends State<_WalletCard> {
  bool _balanceVisible = true;

  String _shortenAddress(String addr) {
    if (addr.length < 12) return addr;
    return '${addr.substring(0, 6)}...${addr.substring(addr.length - 4)}';
  }

  void _showSetAddressDialog(BuildContext context) {
    final ctrl = TextEditingController(text: widget.wallet.address);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Wallet Address'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: '0x...'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              widget.wallet.setAddress(ctrl.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.3),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row
          Row(
            children: [
              const Text('Your Wallet',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w500)),
              const Spacer(),
              GestureDetector(
                onTap: () =>
                    setState(() => _balanceVisible = !_balanceVisible),
                child: Icon(
                  _balanceVisible
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: Colors.white70,
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Balance
          _balanceVisible
              ? Text(
                  '${widget.wallet.balance} ETH',
                  style: GoogleFonts.inter(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                )
              : Text(
                  '••••• ETH',
                  style: GoogleFonts.inter(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),

          const SizedBox(height: 4),
          Text(
            'Sepolia Testnet',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 20),
          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.15),
          ),
          const SizedBox(height: 16),

          // Address row
          Row(
            children: [
              const Icon(Icons.account_circle_outlined,
                  color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showSetAddressDialog(context),
                  child: Text(
                    widget.wallet.address.isNotEmpty
                        ? _shortenAddress(widget.wallet.address)
                        : 'Tap to set address',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontFamily: 'monospace',
                      decoration: TextDecoration.underline,
                      decorationColor: Colors.white54,
                    ),
                  ),
                ),
              ),
              // Copy address
              GestureDetector(
                onTap: () {
                  Clipboard.setData(
                      ClipboardData(text: widget.wallet.address));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Address copied'),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      duration: const Duration(seconds: 1),
                    ),
                  );
                },
                child: const Icon(Icons.copy_rounded,
                    color: Colors.white70, size: 16),
              ),
              const SizedBox(width: 12),
              // Refresh balance
              GestureDetector(
                onTap: () => widget.wallet.refreshBalance(),
                child: const Icon(Icons.refresh_rounded,
                    color: Colors.white70, size: 16),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Quick Actions ─────────────────────────────────────────────────────────────

class _QuickActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Quick Actions'),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            QuickActionButton(
              label: 'Send',
              icon: Icons.arrow_upward_rounded,
              color: AppTheme.sendColor,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SendReceiveScreen())),
            ),
            QuickActionButton(
              label: 'Receive',
              icon: Icons.arrow_downward_rounded,
              color: AppTheme.receiveColor,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SendReceiveScreen())),
            ),
            QuickActionButton(
              label: 'Hash Doc',
              icon: Icons.fingerprint_rounded,
              color: AppTheme.vaultColor,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const DocumentVaultScreen())),
            ),
            QuickActionButton(
              label: 'Encode',
              icon: Icons.code_rounded,
              color: AppTheme.encodeColor,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const EncodingScreen())),
            ),
            QuickActionButton(
              label: 'Sign',
              icon: Icons.draw_rounded,
              color: AppTheme.signColor,
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SignVerifyScreen())),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Feature Highlight Cards ───────────────────────────────────────────────────

class _FeatureCards extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Features'),
        const SizedBox(height: 12),
        InfoCard(
          title: 'Document Vault',
          body: 'Hash any document with SHA-256 and store proof on blockchain. Verify authenticity anytime.',
          color: AppTheme.vaultColor,
          icon: Icons.shield_rounded,
        ),
        const SizedBox(height: 10),
        InfoCard(
          title: 'Encoding Explorer',
          body: 'Live encode/decode between Hex, Base64, SHA-256 and JSON. Understand how blockchain stores data.',
          color: AppTheme.encodeColor,
          icon: Icons.code_rounded,
        ),
        const SizedBox(height: 10),
        InfoCard(
          title: 'ECDSA Sign & Verify',
          body: 'Sign any message with your private key. Anyone can verify it was signed by you — without seeing your key.',
          color: AppTheme.signColor,
          icon: Icons.draw_rounded,
        ),
      ],
    );
  }
}

