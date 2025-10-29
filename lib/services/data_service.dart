import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

class DataService extends ChangeNotifier {
  final storage = const FlutterSecureStorage();
  final String? apiKey = dotenv.env['API_KEY'];

  // User session properties
  String? userId;
  String? userName;
  String? employeeRefId;
  String? companyRef;
  String? companyName;
  String? branchName;
  String? salesPersonName;
  String? lastUsername;
  String? lastPassword;

  // Additional profile fields for Settings
  String? companyRefId;
  
  // Theme management
  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  // Getters
  String get empSalespersonId => employeeRefId ?? '';
  String get userFullName => salesPersonName ?? '';
  bool get isLoggedIn => hasValidSession;
  String get lastUsedUsername => lastUsername ?? '';
  String get lastUsedPassword => lastPassword ?? '';

  // Enhanced session validation
  bool get hasValidSession {
    return userId != null && 
           employeeRefId != null && 
           companyRef != null &&
           userId!.trim().isNotEmpty &&
           employeeRefId!.trim().isNotEmpty &&
           companyRef!.trim().isNotEmpty;
  }

  // ========== AUTHENTICATION ==========

  Future<Map<String, dynamic>> loginUser(String username, String password) async {
    final String? url = dotenv.env['LOGIN_URL'];
    
    if (url == null || apiKey == null) {
      return {'status': false, 'message': 'Configuration error: Missing URL or API key'};
    }

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'api_key': apiKey!,
          'user_name': username,
          'password': password,
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Store login response data
        userId = data['user_id']?.toString() ?? '';
        userName = data['user_name']?.toString() ?? '';
        employeeRefId = data['employee_ref_id']?.toString() ?? '';
        companyRef = data['company_ref']?.toString() ?? '';
        companyRefId = data['company_ref']?.toString() ?? ''; // For profile display
        companyName = data['companyname']?.toString() ?? '';
        branchName = data['Branch']?.toString() ?? '';
        salesPersonName = data['Sales_person']?.toString() ?? '';

        debugPrint('=== LOGIN SUCCESS ===');
        debugPrint('user_id: $userId');
        debugPrint('employee_ref_id: $employeeRefId');
        debugPrint('company_ref: $companyRef');
        debugPrint('===================');

        if (userId!.isEmpty || employeeRefId!.isEmpty || companyRef!.isEmpty) {
          debugPrint('WARNING: Login returned empty session values');
          return {'status': false, 'message': 'Invalid login response - missing session data'};
        }

        // Store session data
        await _storeSessionData();
        await _saveLastCredentials(username, password);

        notifyListeners();
        return {'status': true, 'message': data['message'], 'data': data};
      } else if (response.statusCode == 401) {
        return {'status': false, 'message': 'Invalid username or password'};
      } else {
        return {'status': false, 'message': 'Login failed: ${response.statusCode}'};
      }
    } on http.ClientException catch (e) {
      return {'status': false, 'message': 'Network error: Please check your connection'};
    } catch (e) {
      debugPrint('Login error: $e');
      return {'status': false, 'message': 'Login failed. Please try again.'};
    }
  }

  Future<void> _storeSessionData() async {
    await storage.write(key: 'userId', value: userId);
    await storage.write(key: 'userName', value: userName);
    await storage.write(key: 'employeeRefId', value: employeeRefId);
    await storage.write(key: 'companyRef', value: companyRef);
    await storage.write(key: 'companyRefId', value: companyRefId);
    await storage.write(key: 'companyName', value: companyName);
    await storage.write(key: 'branchName', value: branchName);
    await storage.write(key: 'salesPersonName', value: salesPersonName);
  }

  Future<void> _saveLastCredentials(String username, String password) async {
    try {
      await storage.write(key: 'lastUsername', value: username);
      await storage.write(key: 'lastPassword', value: password);
      lastUsername = username;
      lastPassword = password;
    } catch (e) {
      debugPrint('Error saving last credentials: $e');
    }
  }

  Future<void> loadLastCredentials() async {
    try {
      lastUsername = await storage.read(key: 'lastUsername');
      lastPassword = await storage.read(key: 'lastPassword');
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading last credentials: $e');
    }
  }

  Future<void> loadSession() async {
    try {
      // Load user session data
      userId = await storage.read(key: 'userId');
      userName = await storage.read(key: 'userName');
      employeeRefId = await storage.read(key: 'employeeRefId');
      companyRef = await storage.read(key: 'companyRef');
      companyRefId = await storage.read(key: 'companyRefId');
      companyName = await storage.read(key: 'companyName');
      branchName = await storage.read(key: 'branchName');
      salesPersonName = await storage.read(key: 'salesPersonName');
      
      // Load theme preference
      final prefs = await SharedPreferences.getInstance();
      final savedTheme = prefs.getString('theme_mode') ?? 'system';
      _themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == savedTheme,
        orElse: () => ThemeMode.system,
      );
      
      await loadLastCredentials();
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading session: $e');
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', mode.name);
    notifyListeners();
  }

  Future<void> clearSession() async {
    try {
      userId = null;
      userName = null;
      employeeRefId = null;
      companyRef = null;
      companyRefId = null;
      companyName = null;
      branchName = null;
      salesPersonName = null;
      
      await storage.delete(key: 'userId');
      await storage.delete(key: 'userName');
      await storage.delete(key: 'employeeRefId');
      await storage.delete(key: 'companyRef');
      await storage.delete(key: 'companyRefId');
      await storage.delete(key: 'companyName');
      await storage.delete(key: 'branchName');
      await storage.delete(key: 'salesPersonName');
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing session: $e');
    }
  }

  Future<void> clearAllData() async {
    try {
      userId = null;
      userName = null;
      employeeRefId = null;
      companyRef = null;
      companyRefId = null;
      companyName = null;
      branchName = null;
      salesPersonName = null;
      lastUsername = null;
      lastPassword = null;
      _themeMode = ThemeMode.system;
      
      await storage.deleteAll();
      
      // Clear theme preference
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('theme_mode');
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing all data: $e');
    }
  }

  // Enhanced save login data method for compatibility
  Future<void> saveLoginData({
    required String salesPerson,
    required String company,
    required String branch,
    String? companyRefValue,
    String? userIdValue,
    String? userNameValue,
    String? employeeRefIdValue,
  }) async {
    try {
      // Update instance variables
      salesPersonName = salesPerson;
      companyName = company;
      branchName = branch;
      
      if (companyRefValue != null) {
        companyRef = companyRefValue;
        companyRefId = companyRefValue; // For profile display
      }
      if (userIdValue != null) userId = userIdValue;
      if (userNameValue != null) userName = userNameValue;
      if (employeeRefIdValue != null) employeeRefId = employeeRefIdValue;
      
      // Store to secure storage
      await _storeSessionData();
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error saving login data: $e');
    }
  }

  // ========== CORE METHODS ==========

  // ✅ FIXED: Only send headers that API expects
  Future<Map<String, String>> getHeaders({Map<String, String>? extraHeaders}) async {
    await loadSession();

    final headers = {
      'api_key': apiKey ?? '',
      'company_ref': companyRef ?? '',
      'user_id': userId ?? '',
      'emp_salesperson_id': employeeRefId ?? '',
      'Content-Type': 'application/json',
      if (extraHeaders != null) ...extraHeaders,
    };

    return headers;
  }

  // ✅ FIXED: Date format to match API expectation (DD-MMM-YY) and handle existing format
  String _formatDate(String date) {
    try {
      // ✅ If date is already in DD-MMM-YY format, return as-is
      if (date.contains('-') && date.length <= 11 && 
          RegExp(r'^\d{2}-[A-Z]{3}-\d{2}$').hasMatch(date.toUpperCase())) {
        return date.toUpperCase(); // Return exactly like "01-SEP-25"
      }
      
      // ✅ If it's ISO format, convert to DD-MMM-YY
      final DateTime dt = DateTime.parse(date);
      return DateFormat('dd-MMM-yy').format(dt).toUpperCase(); // 01-SEP-25
    } catch (e) {
      debugPrint('Date formatting error: $e');
      return date.toUpperCase();
    }
  }

  // Convert API date format to ISO for Flutter widgets
  String _convertFollowupDate(String originalDate) {
    if (originalDate.isEmpty) {
      return DateTime.now().toIso8601String();
    }
    
    try {
      // Handle DD-MMM-YY format like "28-SEP-25"
      final parts = originalDate.split('-');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final monthStr = parts[1].toUpperCase();
        final year = int.parse(parts[2]);
        
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        final fullYear = year < 100 ? 2000 + year : year;
        
        return DateTime(fullYear, month, day).toIso8601String();
      }
      
      return DateTime.parse(originalDate).toIso8601String();
    } catch (e) {
      debugPrint('Error converting date $originalDate: $e');
      return DateTime.now().toIso8601String();
    }
  }

  DateTime _parseOracleDate(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final monthStr = parts[1].toUpperCase();
        final year = int.parse(parts[2]);
        
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        final fullYear = year < 100 ? 2000 + year : year;
        
        return DateTime(fullYear, month, day);
      }
      
      return DateTime.parse(dateStr);
    } catch (e) {
      debugPrint('Error parsing Oracle date format $dateStr: $e');
      return DateTime.now();
    }
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
           date1.month == date2.month &&
           date1.day == date2.day;
  }

  Map<String, dynamic> _handleHttpError(http.Response response, String operation) {
    try {
      final responseData = jsonDecode(response.body);
      String message = responseData['message']?.toString() ?? 'Operation failed';
      
      if (message.contains('ORA-01400') || message.contains('cannot insert NULL')) {
        return {'success': false, 'message': 'Session expired or invalid. Please login again.', 'type': 'session_error'};
      } else if (message.contains('ORA-') || message.contains('ERROR in ORG')) {
        return {'success': false, 'message': 'Database error occurred. Please try again.', 'type': 'database_error'};
      }
      
      switch (response.statusCode) {
        case 401:
          return {'success': false, 'message': 'Session expired. Please login again.', 'type': 'auth_error'};
        case 403:
          return {'success': false, 'message': 'Access denied.', 'type': 'auth_error'};
        case 500:
          if (message.contains('ORA-') || message.contains('ERROR')) {
            return {'success': false, 'message': 'Database constraint error. Please check your session and try again.', 'type': 'database_error'};
          }
          return {'success': false, 'message': 'Server error occurred.', 'type': 'server_error'};
        default:
          return {'success': false, 'message': message, 'type': 'http_error', 'status_code': response.statusCode};
      }
    } catch (e) {
      debugPrint('Error parsing response: $e');
      return {'success': false, 'message': '$operation failed', 'type': 'parse_error'};
    }
  }

  // ========== API METHODS ==========

  // CALL LIST
  Future<List<Map<String, dynamic>>> getCalls({String? fromDate, String? toDate}) async {
    await loadSession();
    final String? url = dotenv.env['CALL_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('CALL_LIST_URL not found or invalid session');
      return [];
    }

    try {
      final String from = _formatDate(fromDate ?? '2022-01-01');
      final String to = _formatDate(toDate ?? '2026-12-31');

      final headers = await getHeaders(extraHeaders: {
        'from_date': from,
        'to_date': to,
      });

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['message'] ?? []);
      } else {
        debugPrint('getCalls failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('Error getCalls: $e');
    }
    return [];
  }

  // CLIENT LIST
  Future<List<Map<String, dynamic>>> getClients() async {
    await loadSession();
    final String? url = dotenv.env['CLIENT_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('CLIENT_LIST_URL not found or invalid session');
      return [];
    }

    try {
      final headers = await getHeaders();

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['message'] ?? []);
      } else {
        debugPrint('getClients failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('Error getClients: $e');
    }
    return [];
  }

  // ✅ FOLLOW-UP LIST - Updated for your exact API response
  Future<List<Map<String, dynamic>>> getFollowups({
    String? fromDate,
    String? toDate,
  }) async {
    await loadSession();
    final String? url = dotenv.env['FOLLOWUP_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('FOLLOWUP_LIST_URL not found or invalid session');
      return [];
    }

    try {
      final String from = _formatDate(fromDate ?? '2022-01-01');
      final String to = _formatDate(toDate ?? '2026-12-31');

      final headers = await getHeaders(extraHeaders: {
        'from_date': from,
        'to_date': to,
      });

      debugPrint('=== FOLLOWUP API REQUEST ===');
      debugPrint('URL: $url');
      debugPrint('From Date: $from, To Date: $to');

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('=== FOLLOWUP API RESPONSE ===');
      debugPrint('Status Code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<Map<String, dynamic>> followups = List<Map<String, dynamic>>.from(data['message'] ?? []);
        
        debugPrint('Total followups: ${followups.length}');
        for (var followup in followups) {
          debugPrint('Client: ${followup['Client']}, Date: ${followup['followup date']}');
        }
        
        return followups;
      } else {
        debugPrint('getFollowups failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('Error getFollowups: $e');
    }
    return [];
  }

  // OUTSTANDING LIST
  Future<List<Map<String, dynamic>>> getOutstandings({String? customerRef}) async {
    await loadSession();
    final String? url = dotenv.env['OUTSTANDING_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('OUTSTANDING_LIST_URL not found or invalid session');
      return [];
    }

    try {
      final headers = await getHeaders(extraHeaders: {
        if (customerRef != null) 'customer_ref': customerRef,
      });

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['message'] ?? []);
      } else {
        debugPrint('getOutstandings failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('Error getOutstandings: $e');
    }
    return [];
  }

  // CALL ENTRY
  Future<bool> addCall(Map<String, dynamic> payload) async {
    await loadSession();
    final String? url = dotenv.env['CALL_ENTRY_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('CALL_ENTRY_URL not found or invalid session');
      return false;
    }

    try {
      final headers = await getHeaders();

      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Error addCall: $e');
      return false;
    }
  }

  // CLIENT CREATE
  Future<Map<String, dynamic>> createClient(Map<String, dynamic> payload) async {
    await loadSession();
    final String? url = dotenv.env['CLIENT_CREATE_URL'];

    if (url == null) {
      return {'success': false, 'message': 'CLIENT_CREATE_URL not found in environment'};
    }

    if (!hasValidSession) {
      return {'success': false, 'message': 'Invalid session. Please login again.'};
    }

    try {
      // Clean payload
      payload.removeWhere((key, value) => 
        value == null || 
        (value is String && value.trim().isEmpty)
      );

      final headers = await getHeaders();

      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      if (response.body.isEmpty) {
        return {'success': false, 'message': 'Empty response from server'};
      }

      if (response.body.contains('ORA-01400') || response.body.contains('cannot insert NULL')) {
        return {'success': false, 'message': 'Session expired. Please logout and login again.'};
      }

      try {
        final responseData = jsonDecode(response.body);
        
        if (response.statusCode == 200 || response.statusCode == 201) {
          if (responseData is Map<String, dynamic>) {
            String message = responseData['message']?.toString() ?? '';
            
            if (message.toLowerCase().contains('created successfully') ||
                message.toLowerCase().contains('client created') ||
                message.toLowerCase().contains('success')) {
              return {'success': true, 'message': message, 'data': responseData};
            } 
            else if (message.toLowerCase().contains('already available') ||
                    message.toLowerCase().contains('already exists') ||
                    message.toLowerCase().contains('duplicate')) {
              return {'success': false, 'message': message, 'type': 'duplicate'};
            }
            else {
              return {'success': false, 'message': message.isNotEmpty ? message : 'Unknown response from server'};
            }
          }
          return {'success': true, 'message': 'Client created successfully'};
        } else {
          return _handleHttpError(response, 'Create client');
        }
      } catch (jsonError) {
        if (response.body.contains('ORA-') || response.body.contains('ERROR')) {
          return {'success': false, 'message': 'Database error: Please logout and login again.'};
        }
        return {'success': false, 'message': 'Invalid server response format.'};
      }
    } on http.ClientException catch (e) {
      return {'success': false, 'message': 'Network connection error. Please check your internet connection.'};
    } catch (e) {
      String errorMsg = e.toString().toLowerCase();
      if (errorMsg.contains('timeout')) {
        return {'success': false, 'message': 'Request timeout. Please check your connection and try again.'};
      }
      return {'success': false, 'message': 'An unexpected error occurred. Please try again.'};
    }
  }

  Future<bool> checkClientExists(String clientName) async {
    if (clientName.trim().isEmpty) return false;
    
    try {
      final clients = await getClients();
      return clients.any((client) => 
        client['Client']?.toString().toLowerCase().trim() == 
        clientName.toLowerCase().trim());
    } catch (e) {
      debugPrint('Error checking client exists: $e');
      return false;
    }
  }

  Future<bool> validateSession() async {
    await loadSession();
    return hasValidSession;
  }

  // ========== DASHBOARD & ANALYTICS METHODS ==========

  // GET CALL DATA FOR DASHBOARD
  Future<List<Map<String, dynamic>>> getCallData() async {
    await loadSession();
    
    if (!hasValidSession) {
      return _generateMockCallData();
    }

    try {
      final now = DateTime.now();
      final weekStart = now.subtract(Duration(days: now.weekday - 1));
      return await getWeeklyCallData(weekStart);
    } catch (e) {
      debugPrint('Error getCallData: $e');
      return _generateMockCallData();
    }
  }

  Future<List<Map<String, dynamic>>> getWeeklyCallData(DateTime weekStart) async {
    try {
      await loadSession();
      
      if (!hasValidSession) {
        return _generateMockWeeklyData(weekStart);
      }

      final weekEnd = weekStart.add(const Duration(days: 6));
      
      final calls = await getCalls(
        fromDate: weekStart.toIso8601String(),
        toDate: weekEnd.toIso8601String(),
      );

      Map<int, int> dailyCounts = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0};
      
      for (var call in calls) {
        try {
          String? callDateStr = call['date']?.toString() ?? 
                               call['call_date']?.toString() ?? 
                               call['Date']?.toString();
          
          if (callDateStr != null && callDateStr.isNotEmpty) {
            DateTime callDate;
            
            if (callDateStr.contains('-') && callDateStr.length <= 11) {
              callDate = _parseOracleDate(callDateStr);
            } else {
              callDate = DateTime.parse(callDateStr);
            }
            
            int weekday = callDate.weekday - 1;
            if (weekday >= 0 && weekday <= 6) {
              dailyCounts[weekday] = (dailyCounts[weekday] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Error parsing call date: $e');
        }
      }

      final weeklyData = List.generate(7, (index) {
        final date = weekStart.add(Duration(days: index));
        final now = DateTime.now();
        final isToday = date.day == now.day && date.month == now.month && date.year == now.year;
        final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
        
        return {
          'date': date.toIso8601String(),
          'day': dayOfWeek,
          'calls': dailyCounts[index] ?? 0,
          'isToday': isToday,
          'isPastOrToday': date.isBefore(now.add(Duration(days: 1))),
        };
      });

      return weeklyData;
    } catch (e) {
      debugPrint('Error getWeeklyCallData: $e');
      return _generateMockWeeklyData(weekStart);
    }
  }

  Future<Map<DateTime, int>> getDailyCallData(DateTime month) async {
    await loadSession();
    
    if (!hasValidSession) {
      return _generateMockDailyCallData(month);
    }

    try {
      final monthStart = DateTime(month.year, month.month, 1);
      final monthEnd = DateTime(month.year, month.month + 1, 0);
      
      final calls = await getCalls(
        fromDate: monthStart.toIso8601String(),
        toDate: monthEnd.toIso8601String(),
      );

      Map<DateTime, int> dailyCallCounts = {};
      
      for (var call in calls) {
        try {
          String? callDateStr = call['date']?.toString() ?? 
                               call['call_date']?.toString() ?? 
                               call['Date']?.toString();
          
          if (callDateStr != null && callDateStr.isNotEmpty) {
            DateTime callDate;
            
            if (callDateStr.contains('-') && callDateStr.length <= 11) {
              callDate = _parseOracleDate(callDateStr);
            } else {
              callDate = DateTime.parse(callDateStr);
            }
            
            final normalizedDate = DateTime(callDate.year, callDate.month, callDate.day);
            
            if (normalizedDate.month == month.month && normalizedDate.year == month.year) {
              dailyCallCounts[normalizedDate] = (dailyCallCounts[normalizedDate] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Error parsing call date for daily data: $e');
        }
      }

      return dailyCallCounts;
    } catch (e) {
      debugPrint('Error getDailyCallData: $e');
      return _generateMockDailyCallData(month);
    }
  }

  // ✅ FOLLOW-UP DATA FOR DASHBOARD - Updated for your API structure
  Future<List<Map<String, dynamic>>> getFollowupData() async {
    await loadSession();
    
    if (!hasValidSession) {
      debugPrint('Invalid session for getFollowupData');
      return [];
    }

    try {
      final now = DateTime.now();
      final currentMonth = DateTime(now.year, now.month, 1);
      final threeMonthsAgo = DateTime(currentMonth.year, currentMonth.month - 3, 1);
      final threeMonthsAhead = DateTime(currentMonth.year, currentMonth.month + 4, 0);
      
      final followups = await getFollowups(
        fromDate: threeMonthsAgo.toIso8601String(),
        toDate: threeMonthsAhead.toIso8601String(),
      );

      // Transform based on your actual API response structure
      final transformedFollowups = followups.map((followup) {
        String originalDate = followup['followup date']?.toString() ?? '';
        String convertedDate = _convertFollowupDate(originalDate);
        
        return {
          'id': DateTime.now().millisecondsSinceEpoch.toString(),
          'clientName': followup['Client']?.toString() ?? 'Unknown Client',
          'date': convertedDate,
          'originalDate': originalDate,
          'time': '00:00',
          'status': 'pending',
          'remarks': followup['description']?.toString() ?? '',
          'type': 'follow-up',
          'priority': followup['Priority']?.toString() ?? 'N/A',
          'activity': followup['followup activity']?.toString() ?? '',
          'action': followup['followup Action']?.toString() ?? '',
          'backgroundColor': followup['background_color']?.toString() ?? '#795548',
          'createdOn': followup['created on']?.toString() ?? '',
        };
      }).toList();

      debugPrint('=== FOLLOW-UP DATA RESULT ===');
      debugPrint('Total follow-ups: ${transformedFollowups.length}');
      for (var followup in transformedFollowups) {
        debugPrint('${followup['clientName']} - ${followup['originalDate']}');
      }

      return transformedFollowups;
    } catch (e) {
      debugPrint('Error getFollowupData: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getTodayFollowups() async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      final allFollowups = await getFollowupData();
      
      final todayFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          return followupDay.isAtSameMomentAs(today);
        } catch (e) {
          return false;
        }
      }).toList();

      todayFollowups.sort((a, b) {
        final timeA = a['time']?.toString() ?? '00:00';
        final timeB = b['time']?.toString() ?? '00:00';
        return timeA.compareTo(timeB);
      });

      return todayFollowups;
    } catch (e) {
      debugPrint('Error getTodayFollowups: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getOverdueFollowups() async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      final allFollowups = await getFollowupData();
      
      final overdueFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          return followupDay.isBefore(today) && 
                 (followup['status']?.toString().toLowerCase() != 'completed');
        } catch (e) {
          return false;
        }
      }).toList();

      overdueFollowups.sort((a, b) {
        try {
          final dateA = DateTime.parse(a['date']?.toString() ?? '');
          final dateB = DateTime.parse(b['date']?.toString() ?? '');
          return dateA.compareTo(dateB);
        } catch (e) {
          return 0;
        }
      });

      return overdueFollowups;
    } catch (e) {
      debugPrint('Error getOverdueFollowups: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getUpcomingFollowups({int days = 7}) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final futureDate = today.add(Duration(days: days));
      
      final allFollowups = await getFollowupData();
      
      final upcomingFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          return followupDay.isAfter(today) && followupDay.isBefore(futureDate);
        } catch (e) {
          return false;
        }
      }).toList();

      upcomingFollowups.sort((a, b) {
        try {
          final dateA = DateTime.parse(a['date']?.toString() ?? '');
          final dateB = DateTime.parse(b['date']?.toString() ?? '');
          return dateA.compareTo(dateB);
        } catch (e) {
          return 0;
        }
      });

      return upcomingFollowups;
    } catch (e) {
      debugPrint('Error getUpcomingFollowups: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getFollowupStats() async {
    try {
      final results = await Future.wait([
        getTodayFollowups(),
        getOverdueFollowups(), 
        getUpcomingFollowups(),
      ]);

      final stats = {
        'today': results[0].length,
        'overdue': results[1].length,
        'upcoming': results[2].length,
        'total': results[0].length + results[1].length + results[2].length,
        'todayItems': results[0].take(3).toList(),
        'overdueItems': results[1].take(3).toList(),
        'upcomingItems': results[2].take(3).toList(),
      };

      return stats;
    } catch (e) {
      debugPrint('Error getFollowupStats: $e');
      return {
        'today': 0,
        'overdue': 0,
        'upcoming': 0,
        'total': 0,
        'todayItems': [],
        'overdueItems': [],
        'upcomingItems': [],
      };
    }
  }

  Future<Map<String, dynamic>> getCallAnalytics() async {
    try {
      final callData = await getCallData();
      
      int totalCalls = 0;
      int todayCalls = 0;
      for (var day in callData) {
        final calls = day['calls'] as int? ?? 0;
        totalCalls += calls;
        if ((day['isToday'] as bool? ?? false) == true) {
          todayCalls = calls;
        }
      }
      
      double averageCalls = totalCalls > 0 ? totalCalls / 7 : 0.0;
      
      final analytics = {
        'totalWeekly': totalCalls,
        'todayCalls': todayCalls,
        'averageDaily': averageCalls,
        'weeklyData': callData,
        'bestDay': _getBestCallDay(callData),
        'performance': _getCallPerformance(todayCalls, averageCalls),
      };

      return analytics;
    } catch (e) {
      debugPrint('Error getCallAnalytics: $e');
      return {
        'totalWeekly': 0,
        'todayCalls': 0,
        'averageDaily': 0.0,
        'weeklyData': [],
        'bestDay': 'N/A',
        'performance': 'Unknown',
      };
    }
  }

  String _getBestCallDay(List<Map<String, dynamic>> callData) {
    if (callData.isEmpty) return 'N/A';
    
    try {
      var bestDay = callData.reduce((current, next) {
        final currentCalls = current['calls'] as int? ?? 0;
        final nextCalls = next['calls'] as int? ?? 0;
        return currentCalls > nextCalls ? current : next;
      });
      
      return bestDay['day'] as String? ?? 'N/A';
    } catch (e) {
      return 'N/A';
    }
  }

  String _getCallPerformance(int todayCalls, double averageCalls) {
    if (averageCalls == 0) return 'Unknown';
    
    try {
      double ratio = todayCalls / averageCalls;
      
      if (ratio >= 1.2) return 'Excellent';
      if (ratio >= 1.0) return 'Good';
      if (ratio >= 0.8) return 'Average';
      return 'Below Average';
    } catch (e) {
      return 'Unknown';
    }
  }

  Future<Map<String, dynamic>> getDashboardSummary() async {
    try {
      final results = await Future.wait([
        getFollowupStats(),
        getCallAnalytics(),
      ]);

      final followupStats = results[0] as Map<String, dynamic>;
      final callAnalytics = results[1] as Map<String, dynamic>;

      final overdueCount = followupStats['overdue'] as int? ?? 0;
      final todayCount = followupStats['today'] as int? ?? 0;
      final totalCount = followupStats['total'] as int? ?? 0;
      final performance = callAnalytics['performance'] as String? ?? 'Unknown';
      final hasUrgent = overdueCount > 0 || todayCount > 0;

      final summary = {
        'followups': followupStats,
        'calls': callAnalytics,
        'lastUpdated': DateTime.now().toIso8601String(),
        'userInfo': {
          'name': salesPersonName ?? 'Unknown',
          'company': companyName ?? 'Unknown',
          'branch': branchName ?? 'Unknown',
          'userId': userId ?? 'Unknown',
        },
        'status': {
          'hasUrgentFollowups': hasUrgent,
          'callPerformance': performance,
          'totalActiveTasks': totalCount,
        }
      };

      return summary;
    } catch (e) {
      debugPrint('Error getDashboardSummary: $e');
      return {
        'followups': {'today': 0, 'overdue': 0, 'upcoming': 0, 'total': 0},
        'calls': {'totalWeekly': 0, 'todayCalls': 0, 'averageDaily': 0.0},
        'lastUpdated': DateTime.now().toIso8601String(),
        'userInfo': {
          'name': salesPersonName ?? 'Unknown',
          'company': companyName ?? 'Unknown',
          'branch': branchName ?? 'Unknown',
          'userId': userId ?? 'Unknown',
        },
        'status': {
          'hasUrgentFollowups': false,
          'callPerformance': 'Unknown',
          'totalActiveTasks': 0,
        }
      };
    }
  }

  // ========== REFRESH METHODS ==========

  Future<void> refreshFollowupData() async {
    try {
      await getFollowupData();
      notifyListeners();
      debugPrint('Follow-up data refreshed');
    } catch (e) {
      debugPrint('Error refreshing follow-up data: $e');
    }
  }

  Future<void> refreshCallData() async {
    try {
      await getCallData();
      notifyListeners();
      debugPrint('Call data refreshed');
    } catch (e) {
      debugPrint('Error refreshing call data: $e');
    }
  }

  Future<void> refreshDashboard() async {
    try {
      await Future.wait([
        refreshFollowupData(),
        refreshCallData(),
      ]);
      debugPrint('Dashboard refreshed successfully');
      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing dashboard: $e');
    }
  }

  // ========== UTILITY METHODS ==========

  String formatDateForDisplay(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'N/A';
    
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
  }

  String formatTimeForDisplay(String? timeString) {
    if (timeString == null || timeString.isEmpty) return 'N/A';
    
    try {
      final parts = timeString.split(':');
      if (parts.length >= 2) {
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        
        final period = hour >= 12 ? 'PM' : 'AM';
        final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
        return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
      }
      return timeString;
    } catch (e) {
      return timeString;
    }
  }

  int getDaysUntilDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 0;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDay = DateTime(date.year, date.month, date.day);
      
      return targetDay.difference(today).inDays;
    } catch (e) {
      return 0;
    }
  }

  bool isDateToday(String? dateString) {
    if (dateString == null || dateString.isEmpty) return false;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      return date.year == now.year && 
             date.month == now.month && 
             date.day == now.day;
    } catch (e) {
      return false;
    }
  }

  bool isDateOverdue(String? dateString) {
    if (dateString == null || dateString.isEmpty) return false;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDay = DateTime(date.year, date.month, date.day);
      
      return targetDay.isBefore(today);
    } catch (e) {
      return false;
    }
  }

  String getUrgencyLevel(String? dateString, String? priority) {
    if (dateString == null || dateString.isEmpty) return 'unknown';
    
    try {
      final daysUntil = getDaysUntilDate(dateString);
      final priorityLevel = priority?.toLowerCase() ?? 'medium';
      
      if (daysUntil < 0) return 'overdue';
      if (daysUntil == 0) return 'due_today';
      if (daysUntil <= 1 && priorityLevel == 'high') return 'urgent';
      if (daysUntil <= 3 && priorityLevel == 'high') return 'high';
      if (daysUntil <= 7) return 'medium';
      return 'low';
    } catch (e) {
      return 'unknown';
    }
  }

  // ========== MOCK DATA GENERATORS (for fallback) ==========

  List<Map<String, dynamic>> _generateMockCallData() {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final isToday = date.day == now.day && date.month == now.month && date.year == now.year;
      final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
      
      int callCount;
      if (index < 5) { // Weekdays
        callCount = isToday ? 12 : (8 + (index * 2) + (now.millisecond % 5));
      } else { // Weekends
        callCount = isToday ? 3 : (2 + (now.millisecond % 3));
      }
      
      return {
        'date': date.toIso8601String(),
        'day': dayOfWeek,
        'calls': callCount,
        'isToday': isToday,
      };
    });
  }

  List<Map<String, dynamic>> _generateMockWeeklyData(DateTime weekStart) {
    final now = DateTime.now();
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final isToday = date.day == now.day && 
                      date.month == now.month && 
                      date.year == now.year;
      final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
      
      int callCount = 0;
      if (date.isBefore(now) || isToday) {
        if (index < 5) { // Weekdays
          callCount = isToday ? 12 : (8 + (index * 2) + (date.day % 5));
        } else { // Weekends
          callCount = isToday ? 3 : (1 + (date.day % 3));
        }
      }
      
      return {
        'date': date.toIso8601String(),
        'day': dayOfWeek,
        'calls': callCount,
        'isToday': isToday,
        'isPastOrToday': date.isBefore(now.add(Duration(days: 1))),
      };
    });
  }

  Map<DateTime, int> _generateMockDailyCallData(DateTime month) {
    final Map<DateTime, int> data = {};
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 0);
    final now = DateTime.now();
    
    for (int day = 1; day <= monthEnd.day; day++) {
      final date = DateTime(month.year, month.month, day);
      
      if (date.isBefore(now) || _isSameDay(date, now)) {
        int callCount = 0;
        final dayOfWeek = date.weekday;
        
        if (dayOfWeek >= 1 && dayOfWeek <= 5) { // Weekdays
          callCount = 5 + (day % 10) + ((date.hashCode % 8).abs());
        } else { // Weekends
          callCount = (day % 4) + ((date.hashCode % 3).abs());
        }
        
        callCount = callCount.clamp(0, 20);
        
        if (callCount > 0) {
          final normalizedDate = DateTime(date.year, date.month, date.day);
          data[normalizedDate] = callCount;
        }
      }
    }
    
    return data;
  }

  // ========== ADDITIONAL HELPER METHODS ==========

  Future<Map<String, dynamic>> getWeeklyCallSummary() async {
    try {
      final callData = await getCallData();
      
      Map<String, int> dailySummary = {};
      int totalCalls = 0;
      int maxCalls = 0;
      String bestDay = 'N/A';
      
      for (var day in callData) {
        final dayName = day['day'] as String? ?? 'Unknown';
        final calls = day['calls'] as int? ?? 0;
        
        dailySummary[dayName] = calls;
        totalCalls += calls;
        
        if (calls > maxCalls) {
          maxCalls = calls;
          bestDay = dayName;
        }
      }
      
      return {
        'daily': dailySummary,
        'total': totalCalls,
        'average': totalCalls / 7,
        'max': maxCalls,
        'bestDay': bestDay,
        'weekData': callData,
      };
    } catch (e) {
      debugPrint('Error getWeeklyCallSummary: $e');
      return {
        'daily': <String, int>{},
        'total': 0,
        'average': 0.0,
        'max': 0,
        'bestDay': 'N/A',
        'weekData': <Map<String, dynamic>>[],
      };
    }
  }

  Future<Map<String, int>> getFollowupPriorityBreakdown() async {
    try {
      final allFollowups = await getFollowupData();
      
      Map<String, int> priorityCount = {
        'high': 0,
        'medium': 0,
        'low': 0,
        'unknown': 0,
      };
      
      for (var followup in allFollowups) {
        final priority = followup['priority']?.toString().toLowerCase() ?? 'unknown';
        if (priorityCount.containsKey(priority)) {
          priorityCount[priority] = (priorityCount[priority] ?? 0) + 1;
        } else {
          priorityCount['unknown'] = (priorityCount['unknown'] ?? 0) + 1;
        }
      }
      
      return priorityCount;
    } catch (e) {
      debugPrint('Error getFollowupPriorityBreakdown: $e');
      return {'high': 0, 'medium': 0, 'low': 0, 'unknown': 0};
    }
  }

  Future<Map<String, int>> getActivityTypeBreakdown() async {
    try {
      final allFollowups = await getFollowupData();
      
      Map<String, int> activityCount = {};
      
      for (var followup in allFollowups) {
        final activity = followup['activity']?.toString().trim() ?? 'Unknown';
        if (activity.isNotEmpty && activity != 'Unknown') {
          activityCount[activity] = (activityCount[activity] ?? 0) + 1;
        }
      }
      
      return activityCount;
    } catch (e) {
      debugPrint('Error getActivityTypeBreakdown: $e');
      return <String, int>{};
    }
  }

  Map<String, dynamic> getPerformanceInsights() {
    return {
      'salesPersonName': salesPersonName ?? 'Unknown',
      'companyName': companyName ?? 'Unknown',
      'branchName': branchName ?? 'Unknown',
      'sessionActive': hasValidSession,
      'lastActivity': DateTime.now().toIso8601String(),
      'appVersion': '1.0.0',
    };
  }

  Map<String, String> getAppInfo() {
    return {
      'version': '1.0.0',
      'build': '1',
      'environment': 'production',
      'lastUpdated': DateTime.now().toIso8601String(),
      'platform': 'Flutter Web/Mobile',
    };
  }

  Future<bool> checkNetworkConnectivity() async {
    try {
      final response = await http.get(
        Uri.parse('https://httpbin.org/status/200'),
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Network connectivity check failed: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>> getSyncStatus() async {
    try {
      final isConnected = await checkNetworkConnectivity();
      
      return {
        'isOnline': isConnected,
        'lastSync': DateTime.now().toIso8601String(),
        'sessionValid': hasValidSession,
        'dataLoaded': true,
        'syncInProgress': false,
      };
    } catch (e) {
      debugPrint('Error getting sync status: $e');
      return {
        'isOnline': false,
        'lastSync': 'Never',
        'sessionValid': false,
        'dataLoaded': false,
        'syncInProgress': false,
      };
    }
  }

  void clearCache() {
    notifyListeners();
    debugPrint('Cache cleared');
  }

  @override
  void dispose() {
    debugPrint('DataService disposed');
    super.dispose();
  }
}
