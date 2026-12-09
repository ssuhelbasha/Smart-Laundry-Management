import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../services/session_service.dart';
import '../../services/api_service.dart';

import '../../models/order_model.dart';
import 'place_order_screen.dart';

class CustomerDashboard extends StatefulWidget {
  const CustomerDashboard({super.key});

  @override
  State<CustomerDashboard> createState() => _CustomerDashboardState();
}

class _CustomerDashboardState extends State<CustomerDashboard> {
  String _userName = '';
  double _walletBalance = 0.0;
  List<OrderModel> _recentOrders = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userData = await SessionService.getUserData();
      final userId = userData['userId'];
      if (userId == null) throw Exception('User session invalid');

      _userName = userData['name'] ?? 'Customer';

      // Fetch wallet balance
      final walletData = await ApiService.getWallet(userId);
      _walletBalance = (walletData['walletBalance'] ?? 0).toDouble();

      // Fetch recent orders
      final ordersData = await ApiService.getOrders(userId: userId);
      final allOrders = ordersData.map((o) => OrderModel.fromJson(o)).toList();
      
      // Filter active orders (Pending, Picked Up, Washing, Drying, Out for Delivery)
      _recentOrders = allOrders.where((o) => 
        o.status != 'Delivered' && o.status != 'Rejected' && o.status != 'Refunded'
      ).take(3).toList(); // Show up to 3 active orders
      
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Smart Laundry', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppTheme.primary),
            onPressed: _loadDashboardData,
          ),
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _errorMessage != null
          ? Center(child: Text('Error: $_errorMessage', style: const TextStyle(color: AppTheme.warning)))
          : RefreshIndicator(
              onRefresh: _loadDashboardData,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16.0),
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Welcome Card
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: AppTheme.primary,
                            radius: 24,
                            child: Icon(Icons.person, color: Colors.white, size: 30),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Welcome back,', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14)),
                                Text(_userName, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 20, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Wallet Summary
                    GlassCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Wallet Balance', style: TextStyle(color: AppTheme.textSecondary, fontSize: 14, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text('₹${_walletBalance.toStringAsFixed(2)}', style: const TextStyle(color: AppTheme.primary, fontSize: 28, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Quick Action: Place Order
                    ElevatedButton.icon(
                      onPressed: () async {
                        final result = await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlaceOrderScreen()));
                        if (result == true) {
                          _loadDashboardData();
                        }
                      },
                      icon: const Icon(Icons.add_shopping_cart, size: 24),
                      label: const Text('Place New Order', style: TextStyle(fontSize: 18)),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Active Orders Section
                    const Text('Active Orders', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                    const SizedBox(height: 12),
                    if (_recentOrders.isEmpty)
                      const GlassCard(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(16.0),
                            child: Text('No active orders right now.', style: TextStyle(color: AppTheme.textSecondary)),
                          ),
                        ),
                      )
                    else
                      ..._recentOrders.map((order) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Order #${order.orderId.substring(0, 8)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text('${order.serviceType} - ${order.fabricType}', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                                ],
                              ),
                              Text(order.status, style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600, fontSize: 12)),
                            ],
                          ),
                        ),
                      )),
                  ],
                ),
              ),
            ),
    );
  }
}
