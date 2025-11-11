import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'services/data_service.dart';
import 'pages/login_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/logo_page.dart';
import 'pages/client_list_page.dart';
import 'pages/call_list_page.dart';
import 'pages/call_entry_page.dart';
import 'pages/client_create_page.dart';
import 'pages/outstandings_list_page.dart';
import 'pages/followup_list_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // *** ENHANCED: Environment Loading with Better Error Handling ***
  try {
    await dotenv.load(fileName: "assets/.env");
    debugPrint('✅ Environment file loaded successfully');
    
    // Validate critical environment variables
    final requiredEnvVars = [
      'API_KEY',
      'LOGIN_URL',
      'CALL_LIST_URL',
      'CALL_ENTRY_URL',
      'CALL_ACTIVITY_LIST_URL',
      'CLIENT_LIST_URL',
      'CLIENT_CREATE_URL',
      'CLIENT_LIST_LOV_URL', // New LOV URL validation
      'OUTSTANDING_LIST_URL',
      'FOLLOWUP_LIST_URL',
    ];
    
    final missingVars = <String>[];
    for (final envVar in requiredEnvVars) {
      if (dotenv.env[envVar] == null || dotenv.env[envVar]!.isEmpty) {
        missingVars.add(envVar);
      }
    }
    
    if (missingVars.isNotEmpty) {
      debugPrint('⚠️  Missing environment variables: ${missingVars.join(', ')}');
    } else {
      debugPrint('✅ All required environment variables are present');
    }
    
    // Log environment status (without exposing sensitive data)
    debugPrint('=== ENVIRONMENT STATUS ===');
    debugPrint('API_KEY: ${dotenv.env['API_KEY'] != null ? 'SET' : 'MISSING'}');
    debugPrint('LOGIN_URL: ${dotenv.env['LOGIN_URL'] != null ? 'SET' : 'MISSING'}');
    debugPrint('CLIENT_LIST_LOV_URL: ${dotenv.env['CLIENT_LIST_LOV_URL'] != null ? 'SET' : 'MISSING'}');
    debugPrint('Total env vars: ${dotenv.env.length}');
    debugPrint('=========================');
    
  } catch (e) {
    debugPrint('❌ Failed to load .env file: $e');
    debugPrint('❌ The app may not function properly without environment configuration');
  }
  
  // *** ENHANCED: System UI Configuration ***
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF1565C0),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // *** ENHANCED: DataService Initialization ***
  runApp(
    ChangeNotifierProvider(
      create: (_) {
        final dataService = DataService();
        debugPrint('🚀 DataService created and provided to app');
        return dataService;
      },
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<DataService>(
      builder: (context, dataService, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Fresa Sales App',
          themeMode: dataService.themeMode,
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          initialRoute: '/',
          routes: _buildRoutes(),
          onGenerateRoute: _onGenerateRoute,
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.0),
              ),
              child: child!,
            );
          },
          // *** ENHANCED: Error Handling for Unknown Routes ***
          onUnknownRoute: (settings) {
            debugPrint('❌ Unknown route: ${settings.name}');
            debugPrint('   Available routes: ${_buildRoutes().keys.join(', ')}');
            return MaterialPageRoute(
              builder: (context) => const LogoPage(),
              settings: RouteSettings(
                name: '/',
                arguments: {
                  'error': 'Unknown route: ${settings.name}',
                  'redirected': true,
                },
              ),
            );
          },
        );
      },
    );
  }
  
  ThemeData _buildLightTheme() {
    return ThemeData(
      primarySwatch: Colors.blue,
      brightness: Brightness.light,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1565C0),
        brightness: Brightness.light,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0D47A1),
        foregroundColor: Colors.white,
        elevation: 4,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: const CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        shadowColor: Colors.black26,
        margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1565C0),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          elevation: 2,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF1565C0), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        filled: true,
        fillColor: Colors.grey[50],
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        labelStyle: const TextStyle(fontSize: 14),
        hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF757575)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Color(0xFF1565C0),
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: Color(0xFF263238),
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Color(0xFF263238),
        ),
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Color(0xFF263238),
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: Color(0xFF424242),
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: Color(0xFF424242),
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          color: Color(0xFF757575),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        dense: false,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE0E0E0),
        thickness: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF1565C0);
          }
          return Colors.grey[300];
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF1565C0).withOpacity(0.5);
          }
          return Colors.grey[300];
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
        contentTextStyle: TextStyle(fontSize: 14),
      ),
      // *** FIXED: Enhanced Dialog Theme ***
      dialogTheme: const DialogThemeData(  // ← Changed from DialogTheme to DialogThemeData
        backgroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Color(0xFF263238),
        ),
        contentTextStyle: TextStyle(
          fontSize: 14,
          color: Color(0xFF424242),
        ),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      primarySwatch: Colors.blue,
      brightness: Brightness.dark,
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1565C0),
        brightness: Brightness.dark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1A1A1A),
        foregroundColor: Colors.white,
        elevation: 4,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: const CardThemeData(
        elevation: 4,
        color: Color(0xFF2C2C2C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        shadowColor: Colors.black54,
        margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1565C0),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          elevation: 2,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF424242)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF424242)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF1565C0), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.redAccent, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.redAccent, width: 2),
        ),
        filled: true,
        fillColor: const Color(0xFF2C2C2C),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        labelStyle: const TextStyle(fontSize: 14, color: Color(0xFFBDBDBD)),
        hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF757575)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Color(0xFF1565C0),
        foregroundColor: Colors.white,
        elevation: 4,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        headlineSmall: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          color: Color(0xFFE0E0E0),
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: Color(0xFFE0E0E0),
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          color: Color(0xFFBDBDBD),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: Color(0xFF1E1E1E),
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        dense: false,
        textColor: Colors.white,
        iconColor: Color(0xFFBDBDBD),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF424242),
        thickness: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF1565C0);
          }
          return Colors.grey[600];
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF1565C0).withOpacity(0.5);
          }
          return Colors.grey[600];
        }),
      ),
      scaffoldBackgroundColor: const Color(0xFF121212),
      canvasColor: const Color(0xFF1E1E1E),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xFF2C2C2C),
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      // *** FIXED: Enhanced Dialog Theme for Dark Mode ***
      dialogTheme: const DialogThemeData(  // ← Changed from DialogTheme to DialogThemeData
        backgroundColor: Color(0xFF2C2C2C),
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        contentTextStyle: TextStyle(
          fontSize: 14,
          color: Color(0xFFE0E0E0),
        ),
      ),
    );
  }

  // *** CORRECTED: Route Building with proper context usage ***
  Map<String, WidgetBuilder> _buildRoutes() {
    return {
      '/': (context) => const LogoPage(),
      '/login': (context) => const LoginPage(),
      '/dashboard': (context) => const DashboardPage(),
      '/clientList': (context) {
        try {
          // CORRECT: 'context' is the one provided by the builder function.
          final dataService = Provider.of<DataService>(context, listen: false);
          return ClientListPage(dataService: dataService);
        } catch (e) {
          debugPrint('❌ Error creating ClientListPage: $e');
          return const LogoPage(); // Fallback
        }
      },
      '/callList': (context) {
        try {
          // CORRECT: 'context' is the one provided by the builder function.
          final dataService = Provider.of<DataService>(context, listen: false);
          return CallListPage(dataService: dataService);
        } catch (e) {
          debugPrint('❌ Error creating CallListPage: $e');
          return const LogoPage(); // Fallback
        }
      },
      '/callEntry': (context) {
        try {
          // CORRECT: 'context' is the one provided by the builder function.
          final dataService = Provider.of<DataService>(context, listen: false);
          debugPrint('🔗 Creating CallEntryPage with DataService');
          return CallEntryPage(dataService: dataService);
        } catch (e) {
          debugPrint('❌ Error creating CallEntryPage: $e');
          return const LogoPage(); // Fallback
        }
      },
      '/clientCreate': (context) {
        try {
          // CORRECT: 'context' is the one provided by the builder function.
          final dataService = Provider.of<DataService>(context, listen: false);
          return ClientCreatePage(dataService: dataService);
        } catch (e) {
          debugPrint('❌ Error creating ClientCreatePage: $e');
          return const LogoPage(); // Fallback
        }
      },
      '/outstandings': (context) => const OutstandingsListPage(),
      '/followupList': (context) => const FollowupListPage(),
    };
  }

  // *** CORRECTED: Dynamic Route Generation with proper context usage ***
  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    debugPrint('🔗 Generating dynamic route: ${settings.name}');
    debugPrint('   Route arguments: ${settings.arguments}');
    
    try {
      switch (settings.name) {
        case '/callEntry':
          return MaterialPageRoute(
            builder: (context) {
              // CORRECT: 'context' is the one provided by the builder function.
              final dataService = Provider.of<DataService>(context, listen: false);
              
              if (!dataService.hasValidSession) {
                debugPrint('⚠️  Warning: DataService session is invalid for CallEntry');
              }
              
              debugPrint('✅ CallEntry route generated successfully');
              return CallEntryPage(dataService: dataService);
            },
            settings: settings,
          );
          
        case '/clientCreate':
          return MaterialPageRoute(
            builder: (context) {
              // CORRECT: 'context' is the one provided by the builder function.
              final dataService = Provider.of<DataService>(context, listen: false);
              
              if (!dataService.hasValidSession) {
                debugPrint('⚠️  Warning: DataService session is invalid for ClientCreate');
              }
              
              debugPrint('✅ ClientCreate route generated successfully');
              return ClientCreatePage(dataService: dataService);
            },
            settings: settings,
          );
          
        case '/clientList':
          return MaterialPageRoute(
            builder: (context) {
              // CORRECT: 'context' is the one provided by the builder function.
              final dataService = Provider.of<DataService>(context, listen: false);
              
              if (!dataService.hasValidSession) {
                debugPrint('⚠️  Warning: DataService session is invalid for ClientList');
              }
              
              debugPrint('✅ ClientList route generated successfully');
              return ClientListPage(dataService: dataService);
            },
            settings: settings,
          );
          
        case '/callList':
          return MaterialPageRoute(
            builder: (context) {
              // CORRECT: 'context' is the one provided by the builder function.
              final dataService = Provider.of<DataService>(context, listen: false);
              
              if (!dataService.hasValidSession) {
                debugPrint('⚠️  Warning: DataService session is invalid for CallList');
              }
              
              debugPrint('✅ CallList route generated successfully');
              return CallListPage(dataService: dataService);
            },
            settings: settings,
          );
            
        default:
          debugPrint('❌ No dynamic route handler for: ${settings.name}');
          return null;
      }
    } catch (e, stackTrace) {
      debugPrint('❌ Error generating route ${settings.name}: $e');
      debugPrint('Stack trace: $stackTrace');
      
      return MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Route Error'),
            backgroundColor: Colors.red,
          ),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                const Text(
                  'Failed to load page',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Route: ${settings.name}',
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pushReplacementNamed('/dashboard'),
                  child: const Text('Go to Dashboard'),
                ),
              ],
            ),
          ),
        ),
        settings: settings,
      );
    }
  }
}