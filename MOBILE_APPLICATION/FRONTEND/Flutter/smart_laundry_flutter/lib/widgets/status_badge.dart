import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  Color _getColor() {
    switch (status) {
      case 'Pending':
        return const Color(0xFFF59E0B); // amber-500
      case 'Picked Up':
        return const Color(0xFF3B82F6); // blue-500
      case 'Washing':
        return const Color(0xFF8B5CF6); // purple-500
      case 'Drying':
        return const Color(0xFF14B8A6); // teal-500
      case 'Out for Delivery':
        return const Color(0xFFF97316); // orange-500
      case 'Delivered':
        return const Color(0xFF10B981); // emerald-500
      case 'Rejected':
        return const Color(0xFFEF4444); // red-500
      case 'Refunded':
        return const Color(0xFF6B7280); // gray-500
      default:
        return const Color(0xFF6B7280);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
