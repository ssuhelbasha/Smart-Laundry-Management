 import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'services/session_service.dart';
import 'theme/app_theme.dart';
import 'screens/auth_screen.dart';
import 'screens/customer/customer_main_screen.dart';
import 'screens/staff/staff_main_screen.dart';
import 'screens/admin/admin_main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.init();
  runApp(const SmartLaundryApp());
}

class SmartLaundryApp extends StatelessWidget {
  const SmartLaundryApp({super.key});

  Future<String?> _getInitialRoute() async {
    final isLoggedIn = await SessionService.isLoggedIn();
    if (isLoggedIn) {
      final role = await SessionService.getRole();
      if (role == 'customer') return '/customer';
      if (role == 'staff') return '/staff';
      if (role == 'admin') return '/admin';
    }
    return '/';
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Laundry',
      theme: AppTheme.themeData,
      home: FutureBuilder<String?>(
        future: _getInitialRoute(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final initialRoute = snapshot.data ?? '/';
          
          if (initialRoute == '/customer') return const CustomerMainScreen();
          if (initialRoute == '/staff') return const StaffMainScreen();
          if (initialRoute == '/admin') return const AdminMainScreen();
          
          return const AuthScreen();
        },
      ),
      routes: {
        '/auth': (context) => const AuthScreen(),
        '/customer': (context) => const CustomerMainScreen(),
        '/staff': (context) => const StaffMainScreen(),
        '/admin': (context) => const AdminMainScreen(),
      },
    );
  }
}
