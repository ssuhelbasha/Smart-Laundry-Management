import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/labeled_input.dart';
import '../../widgets/primary_button.dart';
import '../../services/session_service.dart';
import '../../services/api_service.dart';

class CustomerWalletScreen extends StatefulWidget {
  const CustomerWalletScreen({super.key});

  @override
  State<CustomerWalletScreen> createState() => _CustomerWalletScreenState();
}

class _CustomerWalletScreenState extends State<CustomerWalletScreen> {
  double _balance = 0.0;
  bool _isLoading = true;
  String? _errorMessage;
  final TextEditingController _amountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchBalance();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _fetchBalance() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userId = await SessionService.getUserId();
      if (userId == null) throw Exception('User not logged in');

      final walletData = await ApiService.getWallet(userId);
      _balance = (walletData['balance'] ?? 0).toDouble();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _topUp() async {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter an amount.'), backgroundColor: AppTheme.warning));
      return;
    }

    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a valid positive amount.'), backgroundColor: AppTheme.warning));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final userId = await SessionService.getUserId();
      if (userId == null) throw Exception('User not logged in');

      await ApiService.topupWallet(
        userId,
        amount,
      );

      _amountController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Top-up successful!'), backgroundColor: AppTheme.success));
      await _fetchBalance();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.warning));
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('My Wallet', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading && _errorMessage == null
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Error: $_errorMessage', style: const TextStyle(color: AppTheme.warning)),
                      const SizedBox(height: 16),
                      ElevatedButton(onPressed: _fetchBalance, child: const Text('Retry'))
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassCard(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            const Icon(Icons.account_balance_wallet, size: 48, color: AppTheme.primary),
                            const SizedBox(height: 16),
                            const Text('Current Balance', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
                            const SizedBox(height: 8),
                            Text('₹${_balance.toStringAsFixed(2)}', style: const TextStyle(color: AppTheme.primary, fontSize: 40, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      const Text('Top Up Wallet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                      const SizedBox(height: 16),
                      GlassCard(
                        child: Column(
                          children: [
                            LabeledInput(
                              label: 'Amount (\$)',

                              controller: _amountController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            ),
                            const SizedBox(height: 24),
                            PrimaryButton(
                              text: 'Add Funds',
                              isLoading: _isLoading,
                              onPressed: _topUp,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
