import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/primary_button.dart';
import '../../models/order_model.dart';
import '../../services/api_service.dart';
import '../../services/session_service.dart';

class OrderDetailsScreen extends StatefulWidget {
  final OrderModel order;

  const OrderDetailsScreen({super.key, required this.order});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  late OrderReviewModel? _review;
  int _selectedRating = 5;
  final TextEditingController _commentController = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _review = widget.order.review;
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a review comment.'), backgroundColor: AppTheme.warning),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final userId = await SessionService.getUserId();
      if (userId == null) throw Exception('User session expired');

      final res = await ApiService.submitOrderReview(
        widget.order.orderId,
        userId,
        _selectedRating,
        comment,
      );

      final reviewJson = res['review'] as Map<String, dynamic>?;
      setState(() {
        _review = reviewJson != null
            ? OrderReviewModel.fromJson(reviewJson)
            : OrderReviewModel(
                reviewId: '',
                orderId: widget.order.orderId,
                userId: userId,
                staffId: widget.order.assignedStaffId ?? '',
                rating: _selectedRating,
                comment: comment,
                staffName: widget.order.staffName,
              );
        _submitting = false;
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'Review submitted and sent to admin!'),
          backgroundColor: AppTheme.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.warning),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final canShowReviewSection = order.status == 'Delivered' &&
        order.assignedStaffId != null &&
        order.assignedStaffId!.isNotEmpty;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(_review != null);
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: AppBar(
          title: const Text('Order Details', style: TextStyle(color: AppTheme.textPrimary)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: AppTheme.textPrimary),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(_review != null),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Order #${order.orderId.substring(0, 8)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        StatusBadge(status: order.status),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    _buildDetailRow('Service Type', order.serviceType),
                    _buildDetailRow('Fabric Type', order.fabricType),
                    _buildDetailRow('Quantity', '${order.totalQuantity} lbs'),
                    _buildDetailRow('Pickup Date', order.pickupDate.split('T')[0]),
                    _buildDetailRow('Payment Status', order.paymentStatus),
                    if (order.assignedStaffId != null)
                      _buildDetailRow('Assigned Staff', order.staffName ?? order.assignedStaffId!),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Price', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('₹${order.totalPrice.toStringAsFixed(2)}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.primary)),
                      ],
                    ),
                  ],
                ),
              ),
              if (canShowReviewSection) ...[
                const SizedBox(height: 20),
                GlassCard(
                  child: _review != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.verified, color: AppTheme.success, size: 22),
                                SizedBox(width: 8),
                                Text(
                                  'Staff Review Submitted',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Staff: ${order.staffName ?? _review!.staffName ?? order.assignedStaffId}',
                              style: const TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < _review!.rating ? Icons.star : Icons.star_border,
                                  color: Colors.amber,
                                  size: 24,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '"${_review!.comment}"',
                              style: const TextStyle(fontSize: 15, fontStyle: FontStyle.italic, color: AppTheme.textPrimary),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.rate_review, color: Colors.amber, size: 24),
                                SizedBox(width: 8),
                                Text(
                                  'Review Assigned Staff',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Rate ${order.staffName ?? 'the staff member'} who completed your delivery (one review per wash, sent to Admin).',
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(5, (index) {
                                final starVal = index + 1;
                                return IconButton(
                                  onPressed: _submitting ? null : () => setState(() => _selectedRating = starVal),
                                  icon: Icon(
                                    starVal <= _selectedRating ? Icons.star : Icons.star_border,
                                    color: Colors.amber,
                                    size: 34,
                                  ),
                                );
                              }),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _commentController,
                              maxLines: 3,
                              enabled: !_submitting,
                              decoration: const InputDecoration(
                                labelText: 'Your Feedback',
                                hintText: 'How was the pickup, wash quality, and delivery?',
                                border: OutlineInputBorder(),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            PrimaryButton(
                              text: 'Submit Review to Admin',
                              isLoading: _submitting,
                              onPressed: _submitReview,
                            ),
                          ],
                        ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
          Text(value, style: const TextStyle(color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
