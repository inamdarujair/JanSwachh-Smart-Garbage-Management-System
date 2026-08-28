import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme.dart';
import '../core/auth_provider.dart';
import '../shared/components/app_text_field.dart';
import '../shared/components/buttons.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLogin = true;

  // Login fields
  final _loginFormKey = GlobalKey<FormState>();
  final _loginEmail = TextEditingController(text: 'admin@sgms.com');
  final _loginPassword = TextEditingController(text: 'REDACTED_DEMO_PASSWORD');
  bool _loginObscure = true;

  // Register fields
  final _registerFormKey = GlobalKey<FormState>();
  final _registerName = TextEditingController();
  final _registerEmail = TextEditingController();
  final _registerPassword = TextEditingController();
  final _registerConfirm = TextEditingController();
  final _registerPhone = TextEditingController();
  bool _registerObscure = true;
  bool _confirmObscure = true;

  @override
  void initState() {
    super.initState();
    _loginEmail.text = 'admin@sgms.com';
    _loginPassword.text = 'REDACTED_DEMO_PASSWORD';
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() => _isLogin = _tabController.index == 0);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loginEmail.dispose();
    _loginPassword.dispose();
    _registerName.dispose();
    _registerEmail.dispose();
    _registerPassword.dispose();
    _registerConfirm.dispose();
    _registerPhone.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _loginEmail.text.trim().isEmpty ? 'admin@sgms.com' : _loginEmail.text.trim();
    final password = _loginPassword.text.trim().isEmpty ? 'REDACTED_DEMO_PASSWORD' : _loginPassword.text.trim();

    final success = await ref.read(authProvider.notifier).login(
          email: email,
          password: password,
        );
    if (!success && mounted) {
      final errorMsg = ref.read(authProvider).errorMessage;
      _showError(errorMsg ?? 'Login failed');
    }
  }

  Future<void> _handleRegister() async {
    if (!_registerFormKey.currentState!.validate()) return;
    final success = await ref.read(authProvider.notifier).register(
          name: _registerName.text.trim(),
          email: _registerEmail.text.trim(),
          password: _registerPassword.text,
          phone: _registerPhone.text.trim().isNotEmpty
              ? _registerPhone.text.trim()
              : null,
        );
    if (!success && mounted) {
      final errorMsg = ref.read(authProvider).errorMessage;
      _showError(errorMsg ?? 'Registration failed');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppTheme.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())) {
      return 'Enter a valid email';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Name is required';
    if (value.trim().length < 2) return 'Name must be at least 2 characters';
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != _registerPassword.text) return 'Passwords do not match';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authProvider).isLoading;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Minimal Eco-city branding icon
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.recycling_rounded,
                      size: 32,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'JanSwachh',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: AppTheme.primary,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Smart Waste Management & Civic Cleanliness Platform',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.onSurface.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w500,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),

                // Clean Login / Register Tab Switch
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        )
                      ],
                    ),
                    indicatorPadding: const EdgeInsets.all(4),
                    labelColor: AppTheme.primary,
                    unselectedLabelColor: AppTheme.onSurface,
                    dividerHeight: 0,
                    indicatorSize: TabBarIndicatorSize.tab,
                    tabs: const [
                      Tab(text: 'Login'),
                      Tab(text: 'Register'),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: _isLogin
                      ? _buildLoginForm(isLoading)
                      : _buildRegisterForm(isLoading),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginForm(bool isLoading) {
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _loginEmail,
            label: 'Email Address',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: _validateEmail,
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _loginPassword,
            label: 'Password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _loginObscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleLogin(),
            validator: _validatePassword,
            suffixIcon: IconButton(
              icon: Icon(
                _loginObscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              ),
              onPressed: () => setState(() => _loginObscure = !_loginObscure),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            text: 'Login',
            isLoading: isLoading,
            onPressed: _handleLogin,
          ),
          const SizedBox(height: 20),

          // Unobtrusive minimal Demo Account Selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Demo Login: ',
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.onSurface.withValues(alpha: 0.5),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () {
                  _loginEmail.text = 'admin@sgms.com';
                  _loginPassword.text = 'REDACTED_DEMO_PASSWORD';
                  setState(() {});
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    'Admin',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ),
              Text('•', style: TextStyle(fontSize: 10, color: Colors.grey[400])),
              InkWell(
                onTap: () {
                  _loginEmail.text = 'aamir.worker@sgms.com';
                  _loginPassword.text = 'REDACTED_DEMO_PASSWORD';
                  setState(() {});
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    'Worker',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.secondary,
                    ),
                  ),
                ),
              ),
              Text('•', style: TextStyle(fontSize: 10, color: Colors.grey[400])),
              InkWell(
                onTap: () {
                  _loginEmail.text = 'ujair@sgms.com';
                  _loginPassword.text = 'REDACTED_TEST_PASSWORD';
                  setState(() {});
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Text(
                    'Citizen',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterForm(bool isLoading) {
    return Form(
      key: _registerFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _registerName,
            label: 'Full Name',
            prefixIcon: Icons.person_outline_rounded,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            validator: _validateName,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _registerEmail,
            label: 'Email Address',
            prefixIcon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: _validateEmail,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _registerPhone,
            label: 'Phone (optional)',
            prefixIcon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _registerPassword,
            label: 'Password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _registerObscure,
            textInputAction: TextInputAction.next,
            validator: _validatePassword,
            suffixIcon: IconButton(
              icon: Icon(
                _registerObscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              ),
              onPressed: () => setState(() => _registerObscure = !_registerObscure),
            ),
          ),
          const SizedBox(height: 14),
          AppTextField(
            controller: _registerConfirm,
            label: 'Confirm Password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _confirmObscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleRegister(),
            validator: _validateConfirmPassword,
            suffixIcon: IconButton(
              icon: Icon(
                _confirmObscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              ),
              onPressed: () => setState(() => _confirmObscure = !_confirmObscure),
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            text: 'Create Account',
            isLoading: isLoading,
            onPressed: _handleRegister,
          ),
        ],
      ),
    );
  }
}
