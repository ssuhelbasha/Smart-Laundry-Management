import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../models/order_model.dart';
import '../../services/session_service.dart';
import '../../services/api_service.dart';
import 'staff_order_details_screen.dart';

class StaffOrdersScreen extends StatefulWidget {
  const StaffOrdersScreen({super.key});

  @override
  State<StaffOrdersScreen> createState() => _StaffOrdersScreenState();
}

class _StaffOrdersScreenState extends State<StaffOrdersScreen> {
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _staffId;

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
      _staffId = userId;

      final ordersData = await ApiService.getOrders(staffId: userId);
      final allOrders = ordersData.map((o) => OrderModel.fromJson(o)).toList();
      
      // The orders list should show all history for the staff, except maybe rejected.
      // But the dashboard filters out Rejected. We can just show all here, or follow dashboard.
      // Web dashboard only fetches once and filters. We'll follow Web filtering for consistency, but allow Delivered.
      _orders = allOrders.where((o) => o.status != 'Rejected').toList();
      _orders = _orders.reversed.toList();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String orderId, String newStatus, {String? otpCode}) async {
    // Basic status update. OTP is handled by dashboard if needed.
    // In the Orders list, we just update status and refresh.
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      await ApiService.updateOrderStatus(
        orderId, 
        newStatus, 
        staffId: _staffId, 
        otpCode: otpCode,
      );

      if (mounted) {
        Navigator.pop(context); // Remove loading
        _fetchOrders();
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Remove loading
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.warning));
      }
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Pending': return Colors.orange;
      case 'Picked Up': return Colors.blue;
      case 'Washing': return Colors.indigo;
      case 'Drying': return Colors.purple;
      case 'Delivered': return Colors.green;
      default: return Colors.grey;
    }
  }

  Color _getStatusBgColor(String status) {
    switch (status) {
      case 'Pending': return Colors.orange.shade50;
      case 'Picked Up': return Colors.blue.shade50;
      case 'Washing': return Colors.indigo.shade50;
      case 'Drying': return Colors.purple.shade50;
      case 'Delivered': return Colors.green.shade50;
      default: return Colors.grey.shade50;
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
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: AppTheme.primary), onPressed: _fetchOrders),
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _errorMessage != null
          ? Center(child: Text('Error: $_errorMessage', style: const TextStyle(color: AppTheme.warning)))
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
                          onTap: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => StaffOrderDetailsScreen(
                                order: order, 
                                onStatusChange: (newStatus) => _updateStatus(order.orderId, newStatus),
                                onDeliveryRequest: () {
                                  // The dashboard usually handles delivery OTP logic. 
                                  // We'll just prompt them to use the dashboard for delivery to keep it simple and consistent.
                                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please use the Staff Dashboard to initiate delivery.')));
                                },
                              ),
                            )).then((_) => _fetchOrders());
                          },
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border(left: BorderSide(color: _getStatusColor(order.status), width: 4)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 5,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Order #${order.orderId.substring(0, 8)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: _getStatusBgColor(order.status),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: _getStatusColor(order.status)),
                                      ),
                                      child: Text(order.status, style: TextStyle(color: _getStatusColor(order.status), fontSize: 10, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(Icons.person, size: 14, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Text(order.customerName ?? order.userId.substring(0,8), style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('${order.serviceType} (${order.fabricType})', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                    Text('₹${order.totalPrice.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primary, fontSize: 14)),
                                  ],
                                ),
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
