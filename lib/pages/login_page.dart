import 'package:flutter/material.dart';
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

  late AnimationController _logoController;
  late Animation<double> _logoAnimation;
  late AnimationController _formController;
  late Animation<double> _formAnimation;

  late DataService dataService;

  String? savedUsername;
  String? savedPassword;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      dataService = Provider.of<DataService>(context, listen: false);
    });

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _logoAnimation =
        CurvedAnimation(parent: _logoController, curve: Curves.bounceOut);
    _logoController.forward();

    _formController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _formAnimation =
        CurvedAnimation(parent: _formController, curve: Curves.easeIn);
    _formController.forward();

    _loadCredentials();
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

    final username = usernameController.text.trim();
    final password = passwordController.text.trim();

    final loginResponse = await dataService.loginUser(username, password);

    setState(() => _isLoading = false);

    if (loginResponse['status'] == true) {
      // Save credentials for autofill
      await storage.write(key: 'username', value: username);
      await storage.write(key: 'password', value: password);

      if (mounted) {
        Navigator.pushReplacementNamed(context, '/dashboard');
      }
    } else {
      final errorMsg =
          loginResponse['message'] ?? 'Login failed. Check username/password';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    required double width,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: Color(0xFF424242), fontSize: width * 0.04), // Medium Gray
      filled: true,
      fillColor: Colors.white,
      prefixIcon: Icon(icon, color: Colors.blue[900], size: width * 0.05), // Deep Royal Blue
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.blue[900]!, width: 2), // Deep Royal Blue
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300, width: 1),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
      counterText: '',
      contentPadding:
          EdgeInsets.symmetric(vertical: width * 0.03, horizontal: 12),
    );
  }

  @override
  void dispose() {
    _logoController.dispose();
    _formController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    dataService = Provider.of<DataService>(context, listen: false);

    final width = MediaQuery.of(context).size.width;
    final height = MediaQuery.of(context).size.height;
    final padding = width * 0.08;

    return Scaffold(
      backgroundColor: Color(0xFFE3F2FD), // Pastel Sky Blue background
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                        horizontal: padding, vertical: height * 0.05),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Logo section
                        ScaleTransition(
                          scale: _logoAnimation,
                          child: Column(
                            children: [
                              // Logo directly on background
                              Image.asset(
                                'assets/logo.png',
                                width: width * 0.35,
                                height: width * 0.35,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) =>
                                    Icon(
                                  Icons.business,
                                  size: width * 0.2,
                                  color: Colors.blue[900], // Deep Royal Blue
                                ),
                              ),
                              SizedBox(height: height * 0.03),
                              // App name
                              Text(
                                'FRESA SALES APP',
                                style: TextStyle(
                                  fontSize: width * 0.07,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue[900], // Deep Royal Blue
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: height * 0.06),
                        // Form section
                        FadeTransition(
                          opacity: _formAnimation,
                          child: Container(
                            padding: const EdgeInsets.all(28),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.blue[900]!.withOpacity(0.15),
                                  spreadRadius: 2,
                                  blurRadius: 15,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                children: [
                                  // Username field
                                  TextFormField(
                                    controller: usernameController,
                                    maxLength: 50,
                                    style: TextStyle(color: Color(0xFF424242)), // Charcoal Gray
                                    decoration: _inputDecoration(
                                      label: 'Username',
                                      icon: Icons.person,
                                      width: width,
                                    ).copyWith(
                                      hintText: savedUsername != null
                                          ? "Last used: $savedUsername"
                                          : "Enter username",
                                      hintStyle: TextStyle(color: Color(0xFF424242)), // Medium Gray
                                    ),
                                    validator: (value) =>
                                        (value == null || value.isEmpty)
                                            ? 'Enter username'
                                            : null,
                                  ),
                                  SizedBox(height: height * 0.02),
                                  // Password field
                                  TextFormField(
                                    controller: passwordController,
                                    obscureText: _obscurePassword,
                                    maxLength: 50,
                                    style: TextStyle(color: Color(0xFF424242)), // Charcoal Gray
                                    decoration: _inputDecoration(
                                      label: 'Password',
                                      icon: Icons.lock,
                                      width: width,
                                    ).copyWith(
                                      hintText: savedPassword != null
                                          ? "••••••"
                                          : "Enter password",
                                      hintStyle: TextStyle(color: Color(0xFF424242)), // Medium Gray
                                      suffixIcon: IconButton(
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off
                                              : Icons.visibility,
                                          color: Color(0xFF424242), // Medium Gray
                                          size: width * 0.06,
                                        ),
                                        onPressed: () => setState(() =>
                                            _obscurePassword = !_obscurePassword),
                                      ),
                                    ),
                                    validator: (value) =>
                                        (value == null || value.isEmpty)
                                            ? 'Enter password'
                                            : null,
                                  ),
                                  SizedBox(height: height * 0.035),
                                  // Login button
                                  SizedBox(
                                    width: width,
                                    height: height * 0.07,
                                    child: ElevatedButton(
                                      onPressed: _isLoading ? null : _login,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Color(0xFFB2EBF2), // Pastel Teal
                                        foregroundColor: Color(0xFF212121), // Charcoal Gray text
                                        disabledBackgroundColor: Colors.grey[300],
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        elevation: 3,
                                      ),
                                      child: _isLoading
                                          ? SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor: AlwaysStoppedAnimation<Color>(
                                                    Color(0xFF212121)), // Charcoal Gray
                                              ),
                                            )
                                          : Text(
                                              'Login',
                                              style: TextStyle(
                                                fontSize: width * 0.05,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF212121), // Charcoal Gray
                                              ),
                                            ),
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
                // Footer
                Container(
                  color: Colors.white, // White footer
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: Text(
                      '© Powered by Fresa Technologies',
                      style: TextStyle(
                        fontSize: width * 0.025,
                        color: Color(0xFF424242), // Medium Gray
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
