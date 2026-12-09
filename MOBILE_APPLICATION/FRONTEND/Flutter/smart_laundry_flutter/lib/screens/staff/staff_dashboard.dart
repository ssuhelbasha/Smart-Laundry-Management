import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../services/session_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';

class StaffDashboard extends StatefulWidget {
  const StaffDashboard({super.key});

  @override
  State<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends State<StaffDashboard> {
  List<dynamic> _orders = [];
  bool _loading = true;
  double _walletBalance = 0.0;
  String? _userId;
  Timer? _pollingTimer;
  Timer? _cooldownTimer;

  bool _isDeliveryModalOpen = false;
  String? _deliveryOrderId;
  String _otpCode = '';
  int _otpCooldown = 0;
  bool _otpLoading = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    _userId = await SessionService.getUserId();
    if (_userId == null) return;
    
    await _fetchData();
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      _fetchData();
    });
  }

  Future<void> _fetchData() async {
    if (!mounted || _userId == null) return;
    try {
      final results = await Future.wait([
        ApiService.getOrders(staffId: _userId),
        ApiService.getWallet(_userId!),
      ]);

      if (!mounted) return;
      
      final fetchedOrders = (results[0] as List<dynamic>).where((o) => o['status'] != 'Rejected').toList();
      final walletData = results[1] as Map<String, dynamic>;

      setState(() {
        _orders = fetchedOrders;
        _walletBalance = (walletData['walletBalance'] ?? 0.0).toDouble();
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _startCooldown() {
    setState(() => _otpCooldown = 30);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() {
        if (_otpCooldown > 0) {
          _otpCooldown--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  Future<void> _handleInitiateDelivery(String orderId) async {
    try {
      await ApiService.requestDeliveryOtp(orderId);
      if (!mounted) return;
      setState(() {
        _isDeliveryModalOpen = true;
        _deliveryOrderId = orderId;
      });
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg.replaceAll('Exception: ', '')), backgroundColor: AppTheme.warning));
      if (msg.contains('wait') || msg.contains('429')) {
        setState(() {
          _isDeliveryModalOpen = true;
          _deliveryOrderId = orderId;
        });
      }
    }
  }

  Future<void> _updateStatus(String orderId, String newStatus, {String? submittedOtpCode}) async {
    if (newStatus == 'Picked Up') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirm Pickup'),
          content: const Text('Confirm you want to pick up this order?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
          ],
        )
      );
      if (confirm != true) return;
    }

    if (newStatus == 'Rejected') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Reject Order'),
          content: const Text('Are you sure you want to reject this order? It will be refunded to the customer.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reject', style: TextStyle(color: Colors.red))),
          ],
        )
      );
      if (confirm != true) return;
    }

    if (newStatus == 'Delivered') setState(() => _otpLoading = true);
    try {
      await ApiService.updateOrderStatus(orderId, newStatus, staffId: _userId, otpCode: submittedOtpCode);
      if (!mounted) return;
      
      if (newStatus == 'Delivered') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("Delivery verified successfully.\nOrder marked as Delivered."),
          backgroundColor: AppTheme.success,
        ));
        setState(() {
          _isDeliveryModalOpen = false;
          _deliveryOrderId = null;
          _otpCode = '';
        });
      }
      _fetchData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString().replaceAll('Exception: ', '')),
        backgroundColor: AppTheme.warning,
      ));
    } finally {
      if (mounted && newStatus == 'Delivered') {
        setState(() => _otpLoading = false);
      }
    }
  }

  Future<void> _handleLogout() async {
    await SessionService.clearSession();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/');
  }

  Color _getStatusColorText(String status) {
    switch (status) {
      case 'Pending': return Colors.orange.shade700;
      case 'Picked Up': return Colors.blue.shade700;
      case 'Washing': return Colors.indigo.shade700;
      case 'Drying': return Colors.purple.shade700;
      case 'Delivered': return Colors.green.shade700;
      default: return Colors.grey.shade700;
    }
  }

  Color _getStatusColorBg(String status) {
    switch (status) {
      case 'Pending': return Colors.orange.shade100;
      case 'Picked Up': return Colors.blue.shade100;
      case 'Washing': return Colors.indigo.shade100;
      case 'Drying': return Colors.purple.shade100;
      case 'Delivered': return Colors.green.shade100;
      default: return Colors.grey.shade100;
    }
  }
  
  Color _getStatusColorBorder(String status) {
    switch (status) {
      case 'Pending': return Colors.orange.shade500;
      case 'Picked Up': return Colors.blue.shade500;
      case 'Washing': return Colors.indigo.shade500;
      case 'Drying': return Colors.purple.shade500;
      case 'Delivered': return Colors.green.shade500;
      default: return Colors.grey.shade500;
    }
  }

  Widget _buildOtpModal() {
    if (!_isDeliveryModalOpen) return const SizedBox.shrink();
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 20)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  icon: const Icon(Icons.cancel, color: Colors.grey),
                  onPressed: () => setState(() {
                    _isDeliveryModalOpen = false;
                    _deliveryOrderId = null;
                  }),
                ),
              ),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: Colors.blue.shade100, shape: BoxShape.circle),
                child: Icon(Icons.local_shipping, color: Colors.blue.shade600, size: 32),
              ),
              const SizedBox(height: 16),
              const Text("Customer Delivery Verification", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text("Please enter the 6-digit OTP provided by the customer to complete this delivery.", style: TextStyle(fontSize: 14, color: Colors.grey), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              TextField(
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 8),
                decoration: InputDecoration(
                  hintText: '......',
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
                  counterText: "",
                ),
                onChanged: (v) => setState(() => _otpCode = v.replaceAll(RegExp(r'\D'), '')),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade600,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: (_otpCode.length == 6 && !_otpLoading) 
                    ? () => _updateStatus(_deliveryOrderId!, 'Delivered', submittedOtpCode: _otpCode) 
                    : null,
                  child: Text(_otpLoading ? 'Verifying...' : 'Verify OTP & Mark Delivered', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _otpCooldown > 0 ? null : () => _handleInitiateDelivery(_deliveryOrderId!),
                child: Text(
                  _otpCooldown > 0 ? 'Resend OTP in ${_otpCooldown}s' : 'Resend OTP',
                  style: TextStyle(fontWeight: FontWeight.bold, color: _otpCooldown > 0 ? Colors.grey : Colors.blue.shade600),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Staff Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleLogout,
            tooltip: 'Logout',
          )
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _fetchData,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Headers (Deliveries & Tasks, Wallet)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(200),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withAlpha(127)),
                      boxShadow: [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 10)],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.blue.shade100, shape: BoxShape.circle),
                          child: Icon(Icons.local_shipping, color: Colors.blue.shade600, size: 32),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Deliveries & Tasks', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.black87)),
                              Text('Manage your assigned pickups and processing', style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF0D9488)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: const Color(0xFF10B981).withAlpha(76), blurRadius: 15, offset: const Offset(0, 5))],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -20, top: -30,
                          child: Icon(Icons.account_balance_wallet, size: 100, color: Colors.white.withAlpha(51)),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('MY EARNINGS WALLET', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1)),
                            const SizedBox(height: 4),
                            Text('₹${_walletBalance.toStringAsFixed(2)}', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: Colors.white)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Active Work Queue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                      if (_loading) Row(
                        children: [
                          Container(width: 8, height: 8, decoration: BoxDecoration(color: Colors.green.shade500, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          const Text('Live', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      )
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_loading && _orders.isEmpty)
                    const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()))
                  else if (_orders.isEmpty)
                    GlassCard(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
                                child: Icon(Icons.check_box, color: Colors.green.shade400, size: 40),
                              ),
                              const SizedBox(height: 16),
                              const Text("You're all caught up!", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black54)),
                              const SizedBox(height: 8),
                              const Text("No pending pickups or active laundry tasks.", style: TextStyle(color: Colors.grey)),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    ..._orders.map((order) {
                      final statusBg = _getStatusColorBg(order['status']);
                      final statusText = _getStatusColorText(order['status']);
                      final statusBorder = _getStatusColorBorder(order['status']);
                      final customerName = (order['customerName'] as String?)?.isNotEmpty == true ? order['customerName'] : order['userId'].toString().substring(0,8);
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(230),
                          borderRadius: BorderRadius.circular(16),
                          border: Border(top: BorderSide(color: statusBorder, width: 4)),
                          boxShadow: [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 10)],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('ORDER #${order['orderId'].toString().substring(0,8)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1)),
                                        const SizedBox(height: 4),
                                        Text(order['serviceType'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87)),
                                        const SizedBox(height: 2),
                                        Text('${order['fabricType']} • ${order['totalQuantity']} items', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.grey.shade600)),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(12)),
                                    child: Text(order['status'], style: TextStyle(color: statusText, fontWeight: FontWeight.bold, fontSize: 12)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey.shade200)
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 40, height: 40,
                                          decoration: BoxDecoration(color: Colors.blue.shade100, shape: BoxShape.circle),
                                          alignment: Alignment.center,
                                          child: Text(customerName.toString()[0].toUpperCase(), style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold, fontSize: 18)),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(customerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87)),
                                              if (order['customerPhone'] != null)
                                                Row(
                                                  children: [
                                                    Icon(Icons.phone, size: 12, color: Colors.grey.shade500),
                                                    const SizedBox(width: 4),
                                                    Text(order['customerPhone'], style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.grey.shade500)),
                                                  ],
                                                )
                                            ],
                                          ),
                                        )
                                      ],
                                    ),
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 12),
                                      child: Divider(height: 1),
                                    ),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(Icons.access_time, size: 16, color: AppTheme.primary),
                                            const SizedBox(width: 6),
                                            Text('Scheduled: ${DateTime.parse(order['pickupDate']).toLocal().toString().split(' ')[0]}', style: TextStyle(color: Colors.grey.shade700, fontSize: 13, fontWeight: FontWeight.w500)),
                                          ],
                                        ),
                                        Text('₹${(order['totalPrice'] ?? 0).toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                                      ],
                                    )
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              // Action Buttons exactly like Web
                              if (order['status'] == 'Pending') Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      icon: const Icon(Icons.local_shipping, size: 16, color: Colors.white),
                                      label: const Text('Mark Picked Up', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade600, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                      onPressed: () => _updateStatus(order['orderId'], 'Picked Up'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade50, padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
                                    onPressed: () => _updateStatus(order['orderId'], 'Rejected'),
                                    child: Icon(Icons.cancel, color: Colors.red.shade600),
                                  )
                                ],
                              ),
                              if (order['status'] == 'Picked Up') SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.water_drop, size: 16, color: Colors.white),
                                  label: const Text('Start Washing', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo.shade500, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                  onPressed: () => _updateStatus(order['orderId'], 'Washing'),
                                ),
                              ),
                              if (order['status'] == 'Washing') SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.air, size: 16, color: Colors.white),
                                  label: const Text('Move to Drying', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.purple.shade500, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                  onPressed: () => _updateStatus(order['orderId'], 'Drying'),
                                ),
                              ),
                              if (order['status'] == 'Drying') SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  icon: const Icon(Icons.check_box, size: 16, color: Colors.white),
                                  label: const Text('Mark as Delivered', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green.shade500, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                                  onPressed: () => _handleInitiateDelivery(order['orderId']),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          _buildOtpModal(),
        ],
      ),
    );
  }
}
