import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/status_badge.dart';
import '../../services/session_service.dart';
import '../../services/api_service.dart';
import '../../models/order_model.dart';
import 'order_details_screen.dart';

class CustomerOrdersScreen extends StatefulWidget {
  const CustomerOrdersScreen({super.key});

  @override
  State<CustomerOrdersScreen> createState() => _CustomerOrdersScreenState();
}

class _CustomerOrdersScreenState extends State<CustomerOrdersScreen> {
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userId = await SessionService.getUserId();
      if (userId == null) throw Exception('User not logged in');

      final ordersData = await ApiService.getOrders(userId: userId);
      _orders = ordersData.map((o) => OrderModel.fromJson(o)).toList();
      
      // Sort so newest are first (assuming they have createdAt, else just reverse)
      _orders = _orders.reversed.toList();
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
        title: const Text('My Orders', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Error: $_errorMessage', style: const TextStyle(color: AppTheme.warning)),
                      const SizedBox(height: 16),
                      ElevatedButton(onPressed: _fetchOrders, child: const Text('Retry'))
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchOrders,
                  child: _orders.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 100),
                            Center(child: Icon(Icons.receipt_long, size: 64, color: AppTheme.textSecondary)),
                            SizedBox(height: 16),
                            Center(child: Text('No orders found.', style: TextStyle(color: AppTheme.textSecondary, fontSize: 18))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _orders.length,
                          itemBuilder: (context, index) {
                            final order = _orders[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: GestureDetector(
                                onTap: () async {
                                  final updated = await Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => OrderDetailsScreen(order: order),
                                  ));
                                  if (updated == true) {
                                    _fetchOrders();
                                  }
                                },
                                child: GlassCard(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Order #${order.orderId.substring(0, 8)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                          StatusBadge(status: order.status),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          const Icon(Icons.local_laundry_service, size: 16, color: AppTheme.textSecondary),
                                          const SizedBox(width: 8),
                                          Text('${order.serviceType} (${order.fabricType})', style: const TextStyle(color: AppTheme.textSecondary)),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(Icons.calendar_today, size: 16, color: AppTheme.textSecondary),
                                              const SizedBox(width: 8),
                                              Text(order.pickupDate.split('T')[0], style: const TextStyle(color: AppTheme.textSecondary)),
                                            ],
                                          ),
                                          Text('₹${order.totalPrice.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 16)),
                                        ],
                                      ),
                                      if (order.status == 'Delivered' && order.assignedStaffId != null) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Icon(
                                              order.review != null ? Icons.star : Icons.rate_review_outlined,
                                              size: 16,
                                              color: Colors.amber[700],
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              order.review != null
                                                  ? 'Reviewed (${order.review!.rating}/5 ★)'
                                                  : 'Tap to review ${order.staffName ?? "staff"}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: order.review != null ? AppTheme.success : Colors.amber[800],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}
