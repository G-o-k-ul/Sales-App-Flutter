import 'package:flutter/material.dart';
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
  await dotenv.load(fileName: "assets/.env");

  runApp(
    ChangeNotifierProvider(
      create: (_) => DataService(),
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
          
          // Theme Management
          themeMode: dataService.themeMode,
          
          // Light Theme
          theme: ThemeData(
            primarySwatch: Colors.blue,
            brightness: Brightness.light,
            useMaterial3: true,
            
            // Color Scheme
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1565C0),
              brightness: Brightness.light,
            ),
            
            // App Bar Theme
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
            ),
            
            // Card Theme - FIXED: Changed from CardTheme to CardThemeData
            cardTheme: const CardThemeData(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              shadowColor: Colors.black26,
            ),
            
            // Elevated Button Theme
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            
            // Input Decoration Theme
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
              filled: true,
              fillColor: Colors.grey[50],
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            
            // FAB Theme
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Color(0xFF1565C0),
              foregroundColor: Colors.white,
            ),
            
            // Text Theme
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
            
            // Drawer Theme
            drawerTheme: const DrawerThemeData(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
            ),
            
            // List Tile Theme
            listTileTheme: const ListTileThemeData(
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              dense: false,
            ),
            
            // Divider Theme
            dividerTheme: const DividerThemeData(
              color: Color(0xFFE0E0E0),
              thickness: 1,
            ),
            
            // Switch Theme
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
          ),
          
          // Dark Theme
          darkTheme: ThemeData(
            primarySwatch: Colors.blue,
            brightness: Brightness.dark,
            useMaterial3: true,
            
            // Dark Color Scheme
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF1565C0),
              brightness: Brightness.dark,
            ),
            
            // Dark App Bar Theme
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
            ),
            
            // Dark Card Theme - FIXED: Changed from CardTheme to CardThemeData
            cardTheme: const CardThemeData(
              elevation: 4,
              color: Color(0xFF2C2C2C),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              shadowColor: Colors.black54,
            ),
            
            // Dark Elevated Button Theme
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            
            // Dark Input Decoration Theme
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
              filled: true,
              fillColor: const Color(0xFF2C2C2C),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
            
            // Dark FAB Theme
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Color(0xFF1565C0),
              foregroundColor: Colors.white,
            ),
            
            // Dark Text Theme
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
            
            // Dark Drawer Theme
            drawerTheme: const DrawerThemeData(
              backgroundColor: Color(0xFF1E1E1E),
              surfaceTintColor: Colors.transparent,
            ),
            
            // Dark List Tile Theme
            listTileTheme: const ListTileThemeData(
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              dense: false,
              textColor: Colors.white,
              iconColor: Color(0xFFBDBDBD),
            ),
            
            // Dark Divider Theme
            dividerTheme: const DividerThemeData(
              color: Color(0xFF424242),
              thickness: 1,
            ),
            
            // Dark Switch Theme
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
            
            // Dark Scaffold Background
            scaffoldBackgroundColor: const Color(0xFF121212),
            
            // Dark Surface Colors
            canvasColor: const Color(0xFF1E1E1E),
          ),
          
          // Routes
          initialRoute: '/', // LogoPage first
          routes: {
            '/': (context) => const LogoPage(),
            '/login': (context) => const LoginPage(),
            '/dashboard': (context) => const DashboardPage(),
            '/clientList': (context) {
              final dataService = Provider.of<DataService>(context, listen: false);
              return ClientListPage(dataService: dataService);
            },
            '/callList': (context) {
              final dataService = Provider.of<DataService>(context, listen: false);
              return CallListPage(dataService: dataService);
            },
            '/callEntry': (context) {
              final dataService = Provider.of<DataService>(context, listen: false);
              return CallEntryPage(dataService: dataService);
            },
            '/clientCreate': (context) {
              final dataService = Provider.of<DataService>(context, listen: false);
              return ClientCreatePage(dataService: dataService);
            },
            '/outstandings': (context) => const OutstandingsListPage(),
            '/followupList': (context) => const FollowupListPage(),
          },
          
          // Builder for additional theme customizations
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(1.0), // Fixed: Added const
              ),
              child: child!,
            );
          },
        );
      },
    );
  }
}
