class OrderReviewModel {
  final String reviewId;
  final String orderId;
  final String userId;
  final String staffId;
  final int rating;
  final String comment;
  final String? staffName;
  final DateTime? createdAt;

  OrderReviewModel({
    required this.reviewId,
    required this.orderId,
    required this.userId,
    required this.staffId,
    required this.rating,
    required this.comment,
    this.staffName,
    this.createdAt,
  });

  factory OrderReviewModel.fromJson(Map<String, dynamic> json) {
    var date = json['createdAt'] ?? json['created_at'];
    DateTime? parsedDate;
    if (date is int) {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(date);
    } else if (date is String) {
      parsedDate = DateTime.tryParse(date);
    }
    return OrderReviewModel(
      reviewId: (json['reviewId'] ?? json['review_id'])?.toString() ?? '',
      orderId: (json['orderId'] ?? json['order_id'])?.toString() ?? '',
      userId: (json['userId'] ?? json['user_id'])?.toString() ?? '',
      staffId: (json['staffId'] ?? json['staff_id'])?.toString() ?? '',
      rating: int.tryParse((json['rating'] ?? 5).toString()) ?? 5,
      comment: (json['comment'] ?? '').toString(),
      staffName: json['staffName']?.toString(),
      createdAt: parsedDate,
    );
  }
}

class OrderModel {
  final String orderId;
  final String userId;
  final String serviceType;
  final String fabricType;
  final int totalQuantity;
  final String pickupDate;
  final String status;
  final double totalPrice;
  final String paymentStatus;
  final String? assignedStaffId;
  final String? staffName;
  final String? customerName;
  final String? customerPhone;
  final DateTime? createdAt;
  final OrderReviewModel? review;

  OrderModel({
    required this.orderId,
    required this.userId,
    required this.serviceType,
    required this.fabricType,
    required this.totalQuantity,
    required this.pickupDate,
    required this.status,
    required this.totalPrice,
    required this.paymentStatus,
    this.assignedStaffId,
    this.staffName,
    this.customerName,
    this.customerPhone,
    this.createdAt,
    this.review,
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    var date = json['createdAt'] ?? json['created_at'];
    DateTime? parsedDate;
    if (date != null) {
      if (date is int) {
        parsedDate = DateTime.fromMillisecondsSinceEpoch(date);
      } else if (date is String) {
        parsedDate = DateTime.tryParse(date);
      }
    }

    OrderReviewModel? parsedReview;
    if (json['review'] is Map<String, dynamic>) {
      parsedReview = OrderReviewModel.fromJson(json['review']);
    }

    return OrderModel(
      orderId: (json['orderId'] ?? json['order_id'])?.toString() ?? '',
      userId: (json['userId'] ?? json['user_id'])?.toString() ?? '',
      serviceType: (json['serviceType'] ?? json['service_type'])?.toString() ?? '',
      fabricType: (json['fabricType'] ?? json['fabric_type'])?.toString() ?? '',
      totalQuantity: int.tryParse((json['totalQuantity'] ?? json['total_quantity'] ?? 0).toString()) ?? 0,
      pickupDate: (json['pickupDate'] ?? json['pickup_date'])?.toString() ?? '',
      status: (json['status'] ?? 'Pending').toString(),
      totalPrice: double.tryParse((json['totalPrice'] ?? json['total_price'] ?? 0).toString()) ?? 0.0,
      paymentStatus: (json['paymentStatus'] ?? json['payment_status'] ?? 'Pending').toString(),
      assignedStaffId: (json['assignedStaffId'] ?? json['assigned_staff_id'])?.toString(),
      staffName: json['staffName']?.toString(),
      customerName: json['customerName']?.toString(),
      customerPhone: json['customerPhone']?.toString(),
      createdAt: parsedDate,
      review: parsedReview,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'orderId': orderId,
      'userId': userId,
      'serviceType': serviceType,
      'fabricType': fabricType,
      'totalQuantity': totalQuantity,
      'pickupDate': pickupDate,
      'status': status,
      'totalPrice': totalPrice,
      'paymentStatus': paymentStatus,
      'assignedStaffId': assignedStaffId,
    };
  }
}
