import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static String _baseUrl = 'http://127.0.0.1:3000/api';

  static const List<String> _androidCandidates = [
    'http://127.0.0.1:3000/api',
    'http://192.168.137.1:3000/api',
    'http://172.18.107.100:3000/api',
  ];

  static String get baseUrl => _baseUrl;

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString('custom_backend_url');
      if (savedUrl != null && savedUrl.isNotEmpty) {
        _baseUrl = savedUrl;
        return;
      }
    } catch (_) {}

    if (kIsWeb) {
      _baseUrl = 'http://localhost:3000/api';
    } else if (Platform.isAndroid) {
      _baseUrl = 'http://127.0.0.1:3000/api';
    } else {
      _baseUrl = 'http://localhost:3000/api';
    }
  }

  static Future<void> setBaseUrl(String url) async {
    final trimmed = url.trim();
    _baseUrl = trimmed.endsWith('/')
        ? '${trimmed.substring(0, trimmed.length - 1)}/api'
        : (trimmed.endsWith('/api') ? trimmed : '$trimmed/api');
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('custom_backend_url', _baseUrl);
    } catch (_) {}
  }

  static Future<Map<String, String>> _getHeaders() async {
    return {
      'Content-Type': 'application/json',
    };
  }

  static Future<String?> _findReachableAndroidBaseUrl() async {
    for (final candidate in _androidCandidates) {
      if (candidate == _baseUrl) continue;
      try {
        final probe = await http
            .get(Uri.parse('$candidate/pricing'))
            .timeout(const Duration(seconds: 2));
        if (probe.statusCode >= 200 && probe.statusCode < 300) {
          _baseUrl = candidate;
          return candidate;
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<http.Response> _sendWithFallback(
    Future<http.Response> Function(String url) requestFn,
  ) async {
    try {
      return await requestFn(_baseUrl).timeout(const Duration(seconds: 8));
    } on SocketException {
      if (!kIsWeb && Platform.isAndroid) {
        final fallback = await _findReachableAndroidBaseUrl();
        if (fallback != null) {
          return await requestFn(fallback).timeout(const Duration(seconds: 8));
        }
      }
      rethrow;
    } on TimeoutException {
      if (!kIsWeb && Platform.isAndroid) {
        final fallback = await _findReachableAndroidBaseUrl();
        if (fallback != null) {
          return await requestFn(fallback).timeout(const Duration(seconds: 8));
        }
      }
      rethrow;
    } on http.ClientException {
      if (!kIsWeb && Platform.isAndroid) {
        final fallback = await _findReachableAndroidBaseUrl();
        if (fallback != null) {
          return await requestFn(fallback).timeout(const Duration(seconds: 8));
        }
      }
      rethrow;
    }
  }

  static _handleError(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    try {
      final body = jsonDecode(response.body);
      throw Exception(body['message'] ?? 'API Error: ${response.statusCode}');
    } catch (e) {
      if (e is Exception && !e.toString().contains('FormatException')) {
        rethrow;
      }
      throw Exception('API Error: ${response.statusCode} - ${response.body}');
    }
  }

  // AUTH
  static Future<Map<String, dynamic>> login(String email, String password) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/auth/login'),
          headers: headers,
          body: jsonEncode({'email': email, 'password': password}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> register(String email, String password, String role, String otpCode, {String? name, String? phone, String? address, String? locationDetails}) async {
    final body = <String, String>{
      'email': email,
      'password': password,
      'role': role,
      'otp_code': otpCode,
    };
    if (name != null && name.isNotEmpty) body['name'] = name;
    if (phone != null && phone.isNotEmpty) body['phone'] = phone;
    if (address != null && address.isNotEmpty) body['address'] = address;
    if (locationDetails != null && locationDetails.isNotEmpty) body['location_details'] = locationDetails;
    
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/auth/register'),
          headers: headers,
          body: jsonEncode(body),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> sendOtp(String email, String purpose) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/auth/send-otp'),
          headers: headers,
          body: jsonEncode({'email': email, 'purpose': purpose}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> verifyOtp(String email, String otpCode, String purpose) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/auth/verify-otp'),
          headers: headers,
          body: jsonEncode({'email': email, 'otp_code': otpCode, 'purpose': purpose}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> resetPassword(String email, String otpCode, String newPassword) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/auth/reset-password'),
          headers: headers,
          body: jsonEncode({'email': email, 'otp_code': otpCode, 'new_password': newPassword}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  // WALLET
  static Future<Map<String, dynamic>> getWallet(String userId) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.get(
          Uri.parse('$url/wallet/$userId'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> topupWallet(String userId, double amount) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/wallet/topup'),
          headers: headers,
          body: jsonEncode({'userId': userId, 'amount': amount}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> transferWallet(String adminId, String staffId, double amount) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/wallet/transfer'),
          headers: headers,
          body: jsonEncode({'adminId': adminId, 'staffId': staffId, 'amount': amount}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  // ORDERS
  static Future<List<dynamic>> getOrders({String? userId, String? staffId}) async {
    String query = '';
    if (userId != null && userId.isNotEmpty) {
      query = '?userId=$userId';
    } else if (staffId != null && staffId.isNotEmpty) {
      query = '?staffId=$staffId';
    }
    
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.get(
          Uri.parse('$url/orders$query'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> createOrder(Map<String, dynamic> orderData) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/orders'),
          headers: headers,
          body: jsonEncode(orderData),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> updateOrderStatus(String id, String status, {String? staffId, String? otpCode}) async {
    final body = <String, dynamic>{'status': status};
    if (staffId != null) body['staffId'] = staffId;
    if (otpCode != null) body['otpCode'] = otpCode;

    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.put(
          Uri.parse('$url/orders/$id/status'),
          headers: headers,
          body: jsonEncode(body),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> requestDeliveryOtp(String id) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/orders/$id/request-delivery-otp'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> submitOrderReview(
      String orderId, String userId, int rating, String comment) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/orders/$orderId/review'),
          headers: headers,
          body: jsonEncode({
            'userId': userId,
            'rating': rating,
            'comment': comment,
          }),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  // ADMIN
  static Future<List<dynamic>> getStaffApplications() async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.get(
          Uri.parse('$url/admin/staff-applications'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> approveStaff(String userId) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/admin/staff-applications/$userId/approve'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> rejectStaff(String userId, {String reason = ''}) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.post(
          Uri.parse('$url/admin/staff-applications/$userId/reject'),
          headers: headers,
          body: jsonEncode({'reason': reason}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  // USERS
  static Future<List<dynamic>> getUsers() async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.get(
          Uri.parse('$url/users'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  // PRICING
  static Future<Map<String, dynamic>> getPricing() async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.get(
          Uri.parse('$url/pricing'),
          headers: headers,
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }

  static Future<Map<String, dynamic>> updatePricing(double basePrice) async {
    final headers = await _getHeaders();
    final response = await _sendWithFallback((url) => http.put(
          Uri.parse('$url/pricing'),
          headers: headers,
          body: jsonEncode({'basePrice': basePrice}),
        ));
    _handleError(response);
    return jsonDecode(response.body);
  }
}
