import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';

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
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _formController,
      curve: Curves.easeOutCubic,
    ));
    
    _pulseAnimation = Tween<double>(
      begin: 0.95,
      end: 1.05,
    ).animate(_pulseController);

    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 500), () {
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
            Icon(Icons.error_outline, color: Colors.white, size: 20),
            SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: Colors.red[600],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: EdgeInsets.all(16),
        duration: Duration(seconds: 4),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    required double width,
    Widget? suffixIcon,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      labelStyle: TextStyle(
        color: Color(0xFF424242), 
        fontSize: width * 0.04,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: TextStyle(
        color: Color(0xFF9E9E9E), 
        fontSize: width * 0.035,
      ),
      filled: true,
      fillColor: Color(0xFFFAFAFA),
      prefixIcon: Container(
        margin: EdgeInsets.all(12),
        padding: EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.blue[50],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon, 
          color: Colors.blue[700], 
          size: width * 0.05,
        ),
      ),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.blue[700]!, width: 2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.grey.shade200, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.red, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.red, width: 2),
      ),
      counterText: '',
      contentPadding: EdgeInsets.symmetric(vertical: width * 0.04, horizontal: 16),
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

    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final padding = width * 0.06;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFE3F2FD), // Pastel Sky Blue
              Color(0xFFE1F5FE), // Light Blue
              Color(0xFFF3E5F5), // Very Light Purple
            ],
            stops: [0.0, 0.6, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: BouncingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(height: height * 0.06),
                      
                      // Logo section with pulse animation
                      ScaleTransition(
                        scale: _logoAnimation,
                        child: AnimatedBuilder(
                          animation: _pulseAnimation,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: _pulseAnimation.value,
                              child: Container(
                                padding: EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.blue[200]!.withOpacity(0.4),
                                      blurRadius: 20,
                                      spreadRadius: 10,
                                    ),
                                    BoxShadow(
                                      color: Colors.blue[100]!.withOpacity(0.2),
                                      blurRadius: 40,
                                      spreadRadius: 20,
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                  'assets/logo.png',
                                  width: width * 0.25,
                                  height: width * 0.25,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) => Icon(
                                    Icons.business,
                                    size: width * 0.25,
                                    color: Colors.blue[700],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      
                      SizedBox(height: height * 0.03),
                      
                      // Welcome text
                      FadeTransition(
                        opacity: _logoAnimation,
                        child: Column(
                          children: [
                            Text(
                              'Welcome Back',
                              style: TextStyle(
                                fontSize: width * 0.08,
                                fontWeight: FontWeight.bold,
                                color: Colors.blue[800],
                                letterSpacing: 0.5,
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'FRESA SALES APP',
                              style: TextStyle(
                                fontSize: width * 0.05,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue[600],
                                letterSpacing: 1.2,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Sign in to continue',
                              style: TextStyle(
                                fontSize: width * 0.04,
                                color: Color(0xFF616161),
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      SizedBox(height: height * 0.05),
                      
                      // Form section with slide animation
                      SlideTransition(
                        position: _slideAnimation,
                        child: FadeTransition(
                          opacity: _formAnimation,
                          child: Container(
                            padding: EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.blue[100]!.withOpacity(0.3),
                                  spreadRadius: 0,
                                  blurRadius: 30,
                                  offset: Offset(0, 15),
                                ),
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  spreadRadius: 0,
                                  blurRadius: 10,
                                  offset: Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Sign In',
                                    style: TextStyle(
                                      fontSize: width * 0.06,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF212121),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  
                                  SizedBox(height: height * 0.03),
                                  
                                  // Username field
                                  TextFormField(
                                    controller: usernameController,
                                    maxLength: 50,
                                    style: TextStyle(
                                      color: Color(0xFF424242),
                                      fontSize: width * 0.04,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: _inputDecoration(
                                      label: 'Username',
                                      icon: Icons.person_outline,
                                      width: width,
                                      hintText: savedUsername != null
                                          ? "Welcome back, $savedUsername"
                                          : "Enter your username",
                                    ),
                                    validator: (value) => (value == null || value.isEmpty)
                                        ? 'Please enter your username'
                                        : null,
                                  ),
                                  
                                  SizedBox(height: height * 0.025),
                                  
                                  // Password field
                                  TextFormField(
                                    controller: passwordController,
                                    obscureText: _obscurePassword,
                                    maxLength: 50,
                                    style: TextStyle(
                                      color: Color(0xFF424242),
                                      fontSize: width * 0.04,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: _inputDecoration(
                                      label: 'Password',
                                      icon: Icons.lock_outline,
                                      width: width,
                                      hintText: savedPassword != null
                                          ? "••••••••"
                                          : "Enter your password",
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                          color: Color(0xFF616161),
                                          size: width * 0.055,
                                        ),
                                        onPressed: () => setState(() =>
                                            _obscurePassword = !_obscurePassword),
                                      ),
                                    ),
                                    validator: (value) => (value == null || value.isEmpty)
                                        ? 'Please enter your password'
                                        : null,
                                  ),
                                  
                                  SizedBox(height: height * 0.02),
                                  
                                  // Remember me checkbox
                                  Row(
                                    children: [
                                      Transform.scale(
                                        scale: 1.1,
                                        child: Checkbox(
                                          value: _rememberMe,
                                          onChanged: (value) {
                                            setState(() {
                                              _rememberMe = value ?? false;
                                            });
                                          },
                                          activeColor: Colors.blue[600],
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'Remember me',
                                        style: TextStyle(
                                          color: Color(0xFF616161),
                                          fontSize: width * 0.035,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                  
                                  SizedBox(height: height * 0.03),
                                  
                                  // Login button
                                  Container(
                                    height: height * 0.07,
                                    child: ElevatedButton(
                                      onPressed: _isLoading ? null : _login,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _isLoading 
                                            ? Colors.grey[300]
                                            : Color(0xFFB2EBF2),
                                        foregroundColor: Color(0xFF212121),
                                        elevation: _isLoading ? 0 : 8,
                                        shadowColor: Color(0xFFB2EBF2).withOpacity(0.4),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                      ),
                                      child: _isLoading
                                          ? Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                SizedBox(
                                                  width: 20,
                                                  height: 20,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.5,
                                                    valueColor: AlwaysStoppedAnimation<Color>(
                                                        Color(0xFF212121)),
                                                  ),
                                                ),
                                                SizedBox(width: 16),
                                                Text(
                                                  'Signing In...',
                                                  style: TextStyle(
                                                    fontSize: width * 0.045,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF212121),
                                                  ),
                                                ),
                                              ],
                                            )
                                          : Text(
                                              'Sign In',
                                              style: TextStyle(
                                                fontSize: width * 0.05,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF212121),
                                                letterSpacing: 0.5,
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
                      
                      SizedBox(height: height * 0.04),
                    ],
                  ),
                ),
              ),
              
              // Simplified Footer - REMOVED "Secure Login" section
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 16, horizontal: padding),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: Offset(0, -5),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '© Powered by Fresa Technologies',
                    style: TextStyle(
                      fontSize: width * 0.03,
                      color: Color(0xFF616161),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
