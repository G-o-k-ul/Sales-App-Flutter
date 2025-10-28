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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fresa Sales App',
      theme: ThemeData(primarySwatch: Colors.blue),
      initialRoute: '/', // LogoPage first
      routes: {
        '/': (context) => LogoPage(),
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
    );
  }
}
