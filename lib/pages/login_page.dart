import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';

// Color Constants for consistency
class AppColors {
  static const Color primary = Color(0xFF1565C0);
  static const Color primaryDark = Color(0xFF0D47A1);
  static const Color secondary = Color(0xFF42A5F5);
  static const Color accent = Color(0xFF64B5F6);
  static const Color background = Color(0xFFE8F4FD);
  static const Color surface = Color(0xFFE1F4FD);
  static const Color cardBorder = Color(0xFFB3E5FC);
  static const Color textPrimary = Color(0xFF263238);
  static const Color textSecondary = Color(0xFF546E7A);
  static const Color error = Color(0xFFE53935);
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFF9800);
}

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with TickerProviderStateMixin {
  final TextEditingController usernameController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final FlutterSecureStorage storage = const FlutterSecureStorage();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _rememberMe = true;

  late AnimationController _logoController;
  late AnimationController _formController;
  late AnimationController _pulseController;
  
  late Animation<double> _logoAnimation;
  late Animation<double> _formAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<Offset> _slideAnimation;

  late DataService dataService;

  String? savedUsername;
  String? savedPassword;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      dataService = Provider.of<DataService>(context, listen: false);
    });

    _initAnimations();
    _loadCredentials();
  }

  void _initAnimations() {
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    
    _formController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _logoAnimation = CurvedAnimation(
      parent: _logoController, 
      curve: Curves.elasticOut,
    );
    
    _formAnimation = CurvedAnimation(
      parent: _formController, 
      curve: Curves.easeOutCubic,
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _formController,
      curve: Curves.easeOutCubic,
    ));
    
    _pulseAnimation = Tween<double>(
      begin: 0.98,
      end: 1.02,
    ).animate(_pulseController);

    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 300), () {
      _formController.forward();
    });
  }

  Future<void> _loadCredentials() async {
    savedUsername = await storage.read(key: 'username');
    savedPassword = await storage.read(key: 'password');

    if (savedUsername != null) usernameController.text = savedUsername!;
    if (savedPassword != null) passwordController.text = savedPassword!;

    setState(() {});
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    HapticFeedback.lightImpact();

    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    try {
      final loginResponse = await dataService.loginUser(username, password);

      if (loginResponse['status'] == true) {
        // Save credentials if remember me is checked
        if (_rememberMe) {
          await storage.write(key: 'username', value: username);
          await storage.write(key: 'password', value: password);
        }

        // Success feedback - using medium impact for success
        HapticFeedback.mediumImpact();

        if (mounted) {
          Navigator.pushReplacementNamed(context, '/dashboard');
        }
      } else {
        // Error feedback - using heavy impact for errors
        HapticFeedback.heavyImpact();
        
        final errorMsg = loginResponse['message'] ?? 'Login failed. Check username/password';
        if (mounted) {
          _showErrorSnackBar(errorMsg);
        }
      }
    } catch (e) {
      // Network error feedback
      HapticFeedback.heavyImpact();
      if (mounted) {
        _showErrorSnackBar('Network error. Please try again.');
      }
    }

    setState(() => _isLoading = false);
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
          ],
        ),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    Widget? suffixIcon,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      labelStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 11,
      ),
      filled: true,
      fillColor: Colors.white,
      prefixIcon: Container(
        margin: const EdgeInsets.all(6),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Icon(
          icon, 
          color: AppColors.primary, 
          size: 16,
        ),
      ),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
    );
  }

  @override
  void dispose() {
    _logoController.dispose();
    _formController.dispose();
    _pulseController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    dataService = Provider.of<DataService>(context, listen: false);

    final size = MediaQuery.of(context).size;
    final width = size.width;
    final height = size.height;
    final isTablet = width > 600;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.background,
              Color(0xFFE1F5FE),
              Color(0xFFF3E5F5),
            ],
            stops: [0.0, 0.6, 1.0],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isTablet ? width * 0.25 : width * 0.08,
            ),
            child: Column(
              children: [
                // Top section with logo and title
                Expanded(
                  flex: 4,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Logo with reduced size
                      ScaleTransition(
                        scale: _logoAnimation,
                        child: AnimatedBuilder(
                          animation: _pulseAnimation,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _pulseAnimation.value,
                              child: Container(
                                padding: const EdgeInsets.all(15),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.accent.withOpacity(0.3),
                                      blurRadius: 15,
                                      spreadRadius: 3,
                                    ),
                                    BoxShadow(
                                      color: AppColors.primary.withOpacity(0.08),
                                      blurRadius: 25,
                                      spreadRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                  'assets/logo.png',
                                  width: isTablet ? width * 0.12 : width * 0.16,
                                  height: isTablet ? width * 0.12 : width * 0.16,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) => Icon(
                                    Icons.business,
                                    size: isTablet ? width * 0.12 : width * 0.16,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      
                      SizedBox(height: height * 0.02),
                      
                      // App title
                      FadeTransition(
                        opacity: _logoAnimation,
                        child: Text(
                          'FRESA SALES APP',
                          style: TextStyle(
                            fontSize: isTablet ? width * 0.035 : width * 0.045,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Login form section positioned at center
                Expanded(
                  flex: 5,
                  child: SlideTransition(
                    position: _slideAnimation,
                    child: FadeTransition(
                      opacity: _formAnimation,
                      child: Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                          maxWidth: isTablet ? 400 : double.infinity,
                        ),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.accent.withOpacity(0.15),
                              spreadRadius: 0,
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              spreadRadius: 0,
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Sign In',
                                style: TextStyle(
                                  fontSize: isTablet ? 22 : 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              
                              SizedBox(height: height * 0.025),
                              
                              // Username field - reduced size
                              SizedBox(
                                height: 45,
                                child: TextFormField(
                                  controller: usernameController,
                                  maxLength: 50,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  decoration: _inputDecoration(
                                    label: 'Username',
                                    icon: Icons.person_outline,
                                    hintText: savedUsername != null
                                        ? "Welcome back, $savedUsername"
                                        : "Enter your username",
                                  ),
                                  validator: (value) => (value == null || value.isEmpty)
                                      ? 'Please enter your username'
                                      : null,
                                ),
                              ),
                              
                              SizedBox(height: height * 0.015),
                              
                              // Password field - reduced size
                              SizedBox(
                                height: 45,
                                child: TextFormField(
                                  controller: passwordController,
                                  obscureText: _obscurePassword,
                                  maxLength: 50,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  decoration: _inputDecoration(
                                    label: 'Password',
                                    icon: Icons.lock_outline,
                                    hintText: savedPassword != null
                                        ? "••••••••"
                                        : "Enter your password",
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        color: AppColors.textSecondary,
                                        size: 18,
                                      ),
                                      onPressed: () => setState(() =>
                                          _obscurePassword = !_obscurePassword),
                                    ),
                                  ),
                                  validator: (value) => (value == null || value.isEmpty)
                                      ? 'Please enter your password'
                                      : null,
                                ),
                              ),
                              
                              SizedBox(height: height * 0.025),
                              
                              // Login button - compact size
                              SizedBox(
                                height: 45,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _login,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _isLoading 
                                        ? Colors.grey[300]
                                        : AppColors.surface,
                                    foregroundColor: AppColors.textPrimary,
                                    elevation: _isLoading ? 0 : 4,
                                    shadowColor: AppColors.primary.withOpacity(0.25),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(
                                        color: AppColors.cardBorder, 
                                        width: 1
                                      ),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor: AlwaysStoppedAnimation<Color>(
                                                    AppColors.textPrimary),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              'Signing In...',
                                              style: TextStyle(
                                                fontSize: isTablet ? 15 : 14,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          'Sign In',
                                          style: TextStyle(
                                            fontSize: isTablet ? 16 : 15,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.textPrimary,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                
                // Bottom section with footer - reduced
                Expanded(
                  flex: 1,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 8,
                            offset: const Offset(0, -2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.copyright_rounded, color: Colors.grey[600], size: 12),
                          const SizedBox(width: 6),
                          Text(
                            'Powered by Fresa Technologies',
                            style: TextStyle(
                              fontSize: isTablet ? 12 : 11,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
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
