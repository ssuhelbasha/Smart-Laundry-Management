import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/primary_button.dart';
import '../../services/session_service.dart';
import '../../services/api_service.dart';
import '../../models/pricing_model.dart';

class PlaceOrderScreen extends StatefulWidget {
  const PlaceOrderScreen({super.key});

  @override
  State<PlaceOrderScreen> createState() => _PlaceOrderScreenState();
}

class _PlaceOrderScreenState extends State<PlaceOrderScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  double _basePrice = 5.0;

  String _selectedService = 'Wash & Fold';
  String _selectedFabric = 'Mixed';
  int _quantity = 1;
  DateTime? _pickupDate;

  final List<String> _services = ['Wash & Fold', 'Dry Clean', 'Ironing'];
  final List<String> _fabrics = ['Mixed', 'Cotton', 'Silk', 'Wool'];

  @override
  void initState() {
    super.initState();
    _fetchPricing();
  }

  Future<void> _fetchPricing() async {
    try {
      final res = await ApiService.getPricing();
      final pricing = PricingModel.fromJson(res);
      setState(() {
        _basePrice = pricing.basePrice;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  double get _calculatedTotal {
    double total = _basePrice * _quantity;
    if (_selectedService == 'Dry Clean') total *= 1.5;
    if (_selectedService == 'Ironing') total *= 0.8;
    if (_selectedFabric == 'Silk' || _selectedFabric == 'Wool') total *= 1.2;
    return total;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    final picked = await showDatePicker(
      context: context,
      initialDate: _pickupDate != null && !_pickupDate!.isBefore(tomorrow) ? _pickupDate! : tomorrow,
      firstDate: tomorrow,
      lastDate: tomorrow.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _pickupDate = picked;
      });
    }
  }

  Future<void> _placeOrder() async {
    if (_pickupDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a pickup date.'), backgroundColor: AppTheme.warning));
      return;
    }

    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    if (_pickupDate!.isBefore(tomorrow)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pickup date must be a future date (starting from tomorrow).'), backgroundColor: AppTheme.warning));
      return;
    }

    final formattedPickupDate =
        '${_pickupDate!.year}-${_pickupDate!.month.toString().padLeft(2, '0')}-${_pickupDate!.day.toString().padLeft(2, '0')}';
    
    setState(() => _isLoading = true);
    try {
      final userId = await SessionService.getUserId();
      if (userId == null) throw Exception('User not logged in');

      final orderData = {
        'userId': userId,
        'serviceType': _selectedService,
        'fabricType': _selectedFabric,
        'totalQuantity': _quantity,
        'pickupDate': formattedPickupDate,
        'totalPrice': _calculatedTotal,
        'paymentStatus': 'Pending'
      };

      await ApiService.createOrder(orderData);
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order placed successfully!'), backgroundColor: AppTheme.success));
      Navigator.of(context).pop(true); // Return true to refresh dashboard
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
        title: const Text('Place Order', style: TextStyle(color: AppTheme.textPrimary)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppTheme.textPrimary),
      ),
      body: _isLoading && _errorMessage == null
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(child: Text('Error: $_errorMessage', style: const TextStyle(color: AppTheme.warning)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Service Type', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedService,
                              decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
                              items: _services.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedService = val);
                              },
                            ),
                            const SizedBox(height: 16),
                            
                            const Text('Fabric Type', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary)),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedFabric,
                              decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
                              items: _fabrics.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedFabric = val);
                              },
                            ),
                            const SizedBox(height: 16),
                            
                            const Text('Total Quantity (lbs)', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, color: AppTheme.primary),
                                  onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                                ),
                                Text('$_quantity', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline, color: AppTheme.primary),
                                  onPressed: () => setState(() => _quantity++),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            const Text('Pickup Date', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textSecondary)),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: _pickDate,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: Colors.grey.shade300),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(_pickupDate != null ? '${_pickupDate!.year}-${_pickupDate!.month.toString().padLeft(2, '0')}-${_pickupDate!.day.toString().padLeft(2, '0')}' : 'Select Date'),
                                    const Icon(Icons.calendar_today, color: AppTheme.textSecondary, size: 20),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      GlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Estimated Total', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary)),
                            Text('₹${_calculatedTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      PrimaryButton(
                        text: 'Confirm Order',
                        isLoading: _isLoading,
                        onPressed: _placeOrder,
                      )
                    ],
                  ),
                ),
    );
  }
}
