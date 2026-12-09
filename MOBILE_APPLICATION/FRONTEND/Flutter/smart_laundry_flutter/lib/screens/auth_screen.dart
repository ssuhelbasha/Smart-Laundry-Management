import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/session_service.dart';
import '../models/user_model.dart';
import '../theme/app_theme.dart';
import '../widgets/glass_card.dart';
import '../widgets/labeled_input.dart';
import '../widgets/primary_button.dart';
import 'otp_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  String _authMode = 'login'; // 'login', 'register', 'forgot_password'
  String _selectedRole = 'customer'; // 'customer', 'staff'
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    String displayMessage = message;
    if (message.contains('SocketException') ||
        message.contains('Connection timed out') ||
        message.contains('ClientException') ||
        message.contains('Connection refused')) {
      displayMessage =
          'Cannot reach server at ${ApiService.baseUrl}. Tap ⚙️ in the top bar to change server IP.';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(displayMessage),
        backgroundColor: AppTheme.warning,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppTheme.success),
    );
  }

  void _showServerSettingsDialog() {
    final controller = TextEditingController(text: ApiService.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.dns, color: AppTheme.primary),
            SizedBox(width: 8),
            Text('Server Configuration', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Set the backend API address:',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
                labelText: 'API Base URL',
              ),
            ),
            const SizedBox(height: 14),
            const Text('Quick Presets:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ActionChip(
                  label: const Text('USB (127.0.0.1)'),
                  onPressed: () => controller.text = 'http://127.0.0.1:3000/api',
                ),
                ActionChip(
                  label: const Text('Hotspot (192.168.137.1)'),
                  onPressed: () => controller.text = 'http://192.168.137.1:3000/api',
                ),
                ActionChip(
                  label: const Text('Wi-Fi (172.18.107.100)'),
                  onPressed: () => controller.text = 'http://172.18.107.100:3000/api',
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await ApiService.setBaseUrl(controller.text.trim());
              if (!mounted) return;
              Navigator.of(ctx).pop();
              _showSuccess('Server URL updated to: ${ApiService.baseUrl}');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showError('Please fill in both email and password.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await ApiService.login(_emailController.text, _passwordController.text);
      final user = UserModel.fromJson(res['user']);

      await SessionService.saveSession(user);

      if (!mounted) return;

      if (user.role == 'pending_staff') {
        _showError('Your staff application is pending admin approval.');
        await SessionService.clearSession();
      } else if (user.role == 'rejected_staff') {
        _showError('Your staff application was rejected.');
        await SessionService.clearSession();
      } else {
        Navigator.of(context).pushReplacementNamed('/${user.role}');
      }
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _initiateRegistration() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty || _nameController.text.isEmpty) {
      _showError('Please fill in Name, Email, and Password.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ApiService.sendOtp(_emailController.text, 'registration');
      _showSuccess('OTP sent to your email.');

      if (!mounted) return;

      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: _emailController.text,
          purpose: 'registration',
          onVerified: (otpCode) async {
            Navigator.of(context).pop(); // Close OTP screen
            await _completeRegistration(otpCode);
          },
        ),
      ));
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _completeRegistration(String otpCode) async {
    setState(() => _isLoading = true);
    try {
      await ApiService.register(
        _emailController.text,
        _passwordController.text,
        _selectedRole,
        otpCode,
        name: _nameController.text,
        phone: _phoneController.text.isEmpty ? null : _phoneController.text,
        address: _addressController.text.isEmpty ? null : _addressController.text,
        locationDetails: _selectedRole == 'staff' ? _addressController.text : null,
      );
      _showSuccess('Registration successful! Please log in.');
      setState(() {
        _authMode = 'login';
        _passwordController.clear();
      });
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _initiatePasswordReset() async {
    if (_emailController.text.isEmpty) {
      _showError('Please enter your email.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final res = await ApiService.sendOtp(_emailController.text, 'password_reset');
      _showSuccess(res['message'] ?? 'Password reset OTP sent.');

      if (!mounted) return;

      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: _emailController.text,
          purpose: 'password_reset',
          onVerified: (otpCode) async {
            Navigator.of(context).pop(); // Close OTP screen
            await _completePasswordReset(otpCode);
          },
        ),
      ));
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _completePasswordReset(String otpCode) async {
    if (_passwordController.text.isEmpty) {
      _showError('Please enter a new password on the auth screen.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      await ApiService.resetPassword(_emailController.text, otpCode, _passwordController.text);
      _showSuccess('Password reset successfully.');
      setState(() {
        _authMode = 'login';
        _passwordController.clear();
      });
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _submit() {
    if (_authMode == 'login') {
      _handleLogin();
    } else if (_authMode == 'register') {
      _initiateRegistration();
    } else if (_authMode == 'forgot_password') {
      _initiatePasswordReset();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: AppTheme.textSecondary),
            tooltip: 'Server Settings',
            onPressed: _showServerSettingsDialog,
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
          child: GlassCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(
                  child: Icon(Icons.local_laundry_service, size: 64, color: AppTheme.primary),
                ),
                const SizedBox(height: 24),
                Text(
                  _authMode == 'login'
                      ? 'Welcome Back'
                      : _authMode == 'register'
                          ? 'Create Account'
                          : 'Reset Password',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                
                if (_authMode == 'register') ...[
                  LabeledInput(
                    label: 'Name',
                    icon: Icons.person,
                    controller: _nameController,
                  ),
                  const SizedBox(height: 16),
                ],
                
                LabeledInput(
                  label: 'Email Address',
                  icon: Icons.email,
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                
                if (_authMode == 'register') ...[
                  LabeledInput(
                    label: 'Phone (Optional)',
                    icon: Icons.phone,
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),
                  LabeledInput(
                    label: 'Address (Optional)',
                    icon: Icons.location_on,
                    controller: _addressController,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Account Type',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF374151)),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedRole,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'customer', child: Text('Customer')),
                      DropdownMenuItem(value: 'staff', child: Text('Staff Delivery Partner')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedRole = val);
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                LabeledInput(
                  label: _authMode == 'forgot_password' ? 'New Password' : 'Password',
                  icon: Icons.lock,
                  controller: _passwordController,
                  obscureText: true,
                ),
                const SizedBox(height: 24),
                
                PrimaryButton(
                  text: _authMode == 'login'
                      ? 'Login'
                      : _authMode == 'register'
                          ? 'Continue to Verification'
                          : 'Send Reset OTP',
                  isLoading: _isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                
                if (_authMode == 'login')
                  TextButton(
                    onPressed: () => setState(() {
                      _authMode = 'forgot_password';
                      _passwordController.clear();
                    }),
                    child: const Text('Forgot Password?', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold)),
                  ),
                
                TextButton(
                  onPressed: () => setState(() {
                    _authMode = _authMode == 'login' ? 'register' : 'login';
                    _passwordController.clear();
                  }),
                  child: Text(
                    _authMode == 'login' ? "Don't have an account? Sign up" : "Already have an account? Log in",
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
