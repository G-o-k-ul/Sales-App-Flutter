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

  // ✅ NEW: Call data cache to ensure consistency
  Map<String, List<Map<String, dynamic>>> _callDataCache = {};
  DateTime? _lastCallDataFetch;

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

        // Clear cache on new login
        _clearCallCache();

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
      
      _clearCallCache();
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
      
      _clearCallCache();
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

  // ✅ NEW: Convert API date format to ISO for Flutter widgets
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

  // ✅ NEW: Enhanced date parsing helper
  DateTime? _parseCallDate(dynamic callDate) {
    if (callDate == null || callDate.toString().isEmpty) return null;
    
    try {
      final dateStr = callDate.toString().trim();
      
      // Handle DD-MMM-YY format (e.g., "30-OCT-25")
      if (dateStr.contains('-') && dateStr.length <= 11) {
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
      }
      
      // Handle ISO format
      return DateTime.parse(dateStr);
    } catch (e) {
      debugPrint('Error parsing call date: $callDate - $e');
    }
    
    return null;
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

  // ✅ FIXED: Enhanced HTTP error handler with Record_Status analysis
  Map<String, dynamic> _handleHttpError(http.Response response, String operation) {
    try {
      final responseData = jsonDecode(response.body);
      String message = responseData['message']?.toString() ?? 'Operation failed';
      
      debugPrint('=== HTTP ERROR ANALYSIS ===');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Message: $message');
      debugPrint('Response Data: $responseData');
      
      // ✅ Check if error is related to Record_Status
      if (message.toLowerCase().contains('record_status') || 
          message.toLowerCase().contains('status') ||
          response.body.toLowerCase().contains('record_status')) {
        debugPrint('🎯 ERROR RELATED TO RECORD_STATUS DETECTED');
        debugPrint('   Full error context: ${response.body}');
      }
      debugPrint('========================');
      
      if (message.contains('ORA-01400') || message.contains('cannot insert NULL')) {
        return {'success': false, 'message': 'Session expired or required field missing. Please login again.', 'type': 'session_error'};
      } else if (message.contains('ORA-') || message.contains('ERROR in ORG')) {
        return {'success': false, 'message': 'Database error occurred. Please try again.', 'type': 'database_error'};
      }
      
      switch (response.statusCode) {
        case 401:
          return {'success': false, 'message': 'Session expired. Please login again.', 'type': 'auth_error'};
        case 403:
          return {'success': false, 'message': 'Access denied.', 'type': 'auth_error'};
        case 422:
          return {'success': false, 'message': 'Validation error: $message', 'type': 'validation_error'};
        case 500:
          if (message.contains('ORA-') || message.contains('ERROR')) {
            return {'success': false, 'message': 'Database constraint error. Please check your session and try again.', 'type': 'database_error'};
          }
          return {'success': false, 'message': 'Server error occurred.', 'type': 'server_error'};
        default:
          return {'success': false, 'message': message, 'type': 'http_error', 'status_code': response.statusCode};
      }
    } catch (e) {
      debugPrint('Error parsing error response: $e');
      debugPrint('Raw response body: ${response.body}');
      return {'success': false, 'message': '$operation failed', 'type': 'parse_error'};
    }
  }

  // ✅ CRITICAL FIX: Helper method to get proper Sunday-start week beginning
  DateTime _getSundayWeekStart(DateTime date) {
    // Normalize the date to remove time component
    final normalizedDate = DateTime(date.year, date.month, date.day);
    
    // Calculate days since Sunday (Sunday = 0, Monday = 1, ..., Saturday = 6)
    final daysSinceSunday = normalizedDate.weekday % 7;
    
    // Subtract days to get to Sunday
    return normalizedDate.subtract(Duration(days: daysSinceSunday));
  }

  // ✅ CRITICAL FIX: Helper method to get Sunday-based weekday index (0=Sunday, 6=Saturday)
  int _getSundayWeekdayIndex(DateTime date) {
    // Flutter's weekday: Monday=1, Sunday=7
    // We need: Sunday=0, Monday=1, ..., Saturday=6
    return date.weekday % 7;
  }

  // ✅ NEW: Cache management methods
  void _clearCallCache() {
    _callDataCache.clear();
    _lastCallDataFetch = null;
    debugPrint('🗑️  Call data cache cleared');
  }

  bool _isCacheValid(String cacheKey, {Duration validity = const Duration(minutes: 5)}) {
    if (!_callDataCache.containsKey(cacheKey) || _lastCallDataFetch == null) {
      return false;
    }
    return DateTime.now().difference(_lastCallDataFetch!) < validity;
  }

  String _generateCacheKey(String? fromDate, String? toDate) {
    return '${fromDate ?? 'null'}_${toDate ?? 'null'}';
  }

  // ========== ENHANCED API METHODS ==========

  // ✅ COMPLETELY REWRITTEN: Unified call data fetching with caching and enhanced debugging
  Future<List<Map<String, dynamic>>> getCalls({
    String? fromDate, 
    String? toDate, 
    bool forceRefresh = false,
    bool enableCache = true,
  }) async {
    await loadSession();
    final String? url = dotenv.env['CALL_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('❌ CALL_LIST_URL not found or invalid session');
      return [];
    }

    try {
      final String from = _formatDate(fromDate ?? '2022-01-01');
      final String to = _formatDate(toDate ?? '2026-12-31');
      final String cacheKey = _generateCacheKey(from, to);

      debugPrint('🔍 GETCALLS REQUEST DEBUG');
      debugPrint('URL: $url');
      debugPrint('Date Range: $from to $to');
      debugPrint('Cache Key: $cacheKey');
      debugPrint('Force Refresh: $forceRefresh');
      debugPrint('Enable Cache: $enableCache');

      // ✅ Check cache first (if enabled and not forcing refresh)
      if (enableCache && !forceRefresh && _isCacheValid(cacheKey)) {
        final cachedData = _callDataCache[cacheKey]!;
        debugPrint('✅ Returning cached data: ${cachedData.length} calls');
        return cachedData;
      }

      final headers = await getHeaders(extraHeaders: {
        'from_date': from,
        'to_date': to,
      });

      debugPrint('📤 Sending request with headers:');
      headers.forEach((key, value) => debugPrint('   $key: $value'));

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('📞 GETCALLS RESPONSE DEBUG');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body Length: ${response.body.length}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final calls = List<Map<String, dynamic>>.from(data['message'] ?? []);
        
        debugPrint('✅ Parsed ${calls.length} calls from API response');
        
        // ✅ Enhanced debugging: Log sample calls and their dates
        if (calls.isNotEmpty) {
          debugPrint('📋 Sample call data:');
          for (int i = 0; i < calls.length && i < 5; i++) {
            final call = calls[i];
            final callDate = call['call_date'] ?? call['date'] ?? call['Date'] ?? 'No date';
            final clientName = call['client_name'] ?? call['Client'] ?? call['client'] ?? 'No name';
            debugPrint('   ${i + 1}. $clientName - Date: $callDate');
          }
          
          // ✅ Date range validation
          final parsedCalls = calls.where((call) {
            final callDateStr = call['call_date']?.toString() ?? 
                               call['date']?.toString() ?? 
                               call['Date']?.toString();
            
            if (callDateStr == null) return false;
            
            final callDate = _parseCallDate(callDateStr);
            if (callDate == null) return false;
            
            final fromDateTime = _parseCallDate(from);
            final toDateTime = _parseCallDate(to);
            
            if (fromDateTime != null && toDateTime != null) {
              return callDate.isAtSameMomentAs(fromDateTime) || 
                     callDate.isAtSameMomentAs(toDateTime) ||
                     (callDate.isAfter(fromDateTime) && callDate.isBefore(toDateTime.add(Duration(days: 1))));
            }
            
            return true;
          }).toList();
          
          debugPrint('✅ After date filtering: ${parsedCalls.length} calls match the range');
          
          // ✅ Cache the results if caching is enabled
          if (enableCache) {
            _callDataCache[cacheKey] = parsedCalls;
            _lastCallDataFetch = DateTime.now();
            debugPrint('💾 Cached ${parsedCalls.length} calls with key: $cacheKey');
          }
          
          return parsedCalls;
        }
        
        // Empty response handling
        debugPrint('⚠️  API returned empty call list');
        if (enableCache) {
          _callDataCache[cacheKey] = [];
          _lastCallDataFetch = DateTime.now();
        }
        
        return [];
      } else {
        debugPrint('❌ getCalls failed: ${response.statusCode}');
        debugPrint('Response Body: ${response.body}');
      }
    } catch (e) {
      debugPrint('❌ Error in getCalls: $e');
    }
    return [];
  }

  // ✅ CRITICAL FIX: Use week range for consistent results 
  Future<List<Map<String, dynamic>>> getCallsForDate(DateTime date, {bool forceRefresh = false}) async {
    try {
      debugPrint('🎯 GETTING CALLS FOR SPECIFIC DATE');
      debugPrint('Target Date: $date');

      // ✅ CRITICAL FIX: Always use weekly range to ensure consistency
      final weekStart = _getSundayWeekStart(date);
      final weekEnd = weekStart.add(const Duration(days: 6));
      
      debugPrint('🔍 Using weekly range for consistency: $weekStart to $weekEnd');

      // Get all calls in the week range  
      final allCalls = await getCalls(
        fromDate: weekStart.toIso8601String(),
        toDate: weekEnd.toIso8601String(),
        forceRefresh: forceRefresh,
      );

      debugPrint('📞 Weekly range query returned: ${allCalls.length} calls');

      // Filter to exact date
      final dateSpecificCalls = allCalls.where((call) {
        final callDate = _parseCallDate(call['call_date'] ?? call['date'] ?? call['Date']);
        if (callDate == null) return false;
        return _isSameDay(callDate, date);
      }).toList();

      debugPrint('✅ After filtering to exact date: ${dateSpecificCalls.length} calls');

      // Additional debugging for each matching call
      for (int i = 0; i < dateSpecificCalls.length; i++) {
        final call = dateSpecificCalls[i];
        final clientName = call['client_name'] ?? call['Client'] ?? 'Unknown';
        final callDate = call['call_date'] ?? call['date'] ?? call['Date'];
        debugPrint('   Match ${i + 1}: $clientName on $callDate');
      }

      return dateSpecificCalls;
    } catch (e) {
      debugPrint('❌ Error in getCallsForDate: $e');
      return [];
    }
  }

  // ✅ NEW: Get call count for a specific date
  Future<int> getCallCountForDate(DateTime date, {bool forceRefresh = false}) async {
    try {
      final calls = await getCallsForDate(date, forceRefresh: forceRefresh);
      final count = calls.length;
      
      debugPrint('📊 Call count for ${date.toIso8601String().split('T')[0]}: $count calls');
      
      return count;
    } catch (e) {
      debugPrint('❌ Error in getCallCountForDate: $e');
      return 0;
    }
  }

  // ✅ NEW: Batch call count fetching for dashboard efficiency
  Future<Map<DateTime, int>> getCallCountsForDateRange(
    DateTime startDate, 
    DateTime endDate, {
    bool forceRefresh = false,
  }) async {
    try {
      debugPrint('📊 BATCH CALL COUNTS REQUEST');
      debugPrint('Date Range: $startDate to $endDate');

      final calls = await getCalls(
        fromDate: startDate.toIso8601String(),
        toDate: endDate.toIso8601String(),
        forceRefresh: forceRefresh,
      );

      debugPrint('📞 Total calls fetched for range: ${calls.length}');

      Map<DateTime, int> dailyCounts = {};

      for (var call in calls) {
        try {
          final callDateStr = call['call_date']?.toString() ?? 
                             call['date']?.toString() ?? 
                             call['Date']?.toString();
          
          if (callDateStr != null) {
            final callDate = _parseCallDate(callDateStr);
            if (callDate != null) {
              final normalizedDate = DateTime(callDate.year, callDate.month, callDate.day);
              dailyCounts[normalizedDate] = (dailyCounts[normalizedDate] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Error processing call date: $e');
        }
      }

      debugPrint('📊 Daily counts generated for ${dailyCounts.length} days:');
      dailyCounts.forEach((date, count) {
        debugPrint('   ${date.toIso8601String().split('T')[0]}: $count calls');
      });

      return dailyCounts;
    } catch (e) {
      debugPrint('❌ Error in getCallCountsForDateRange: $e');
      return {};
    }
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

      final success = response.statusCode == 200 || response.statusCode == 201;
      
      if (success) {
        // Clear cache to ensure fresh data on next fetch
        _clearCallCache();
        debugPrint('✅ Call added successfully, cache cleared');
      }

      return success;
    } catch (e) {
      debugPrint('Error addCall: $e');
      return false;
    }
  }

  // ✅ FIXED: CLIENT CREATE with protected Record_Status and enhanced debugging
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
      // ✅ CRITICAL FIX: Protect Record_Status from being removed
      final String recordStatus = payload['Record_Status']?.toString() ?? 'PENDING';
      
      debugPrint('=== CREATECLIENT DATASERVICE DEBUG ===');
      debugPrint('Original payload Record_Status: ${payload["Record_Status"]}');
      debugPrint('Protected recordStatus: $recordStatus');
      debugPrint('Original payload keys: ${payload.keys.toList()}');
      debugPrint('Original payload: $payload');

      // ✅ SMART CLEANUP: Clean payload but PRESERVE Record_Status and other critical fields
      final criticalFields = ['Record_Status', 'Client_Name', 'company_ref', 'user_id'];
      
      payload.removeWhere((key, value) => 
        value == null || 
        (value is String && value.trim().isEmpty && !criticalFields.contains(key))
      );

      // ✅ FORCE: Ensure Record_Status is in payload with correct value
      payload['Record_Status'] = recordStatus;

      debugPrint('After cleanup Record_Status: ${payload["Record_Status"]}');
      debugPrint('After cleanup keys: ${payload.keys.toList()}');
      debugPrint('Final payload: $payload');

      final headers = await getHeaders();

      // ✅ ENHANCED DEBUG: Log complete request details
      debugPrint('=== SENDING TO API ===');
      debugPrint('URL: $url');
      debugPrint('Method: POST');
      debugPrint('Headers:');
      headers.forEach((key, value) => debugPrint('   $key: $value'));
      debugPrint('Body (JSON): ${jsonEncode(payload)}');
      debugPrint('Record_Status in body: ${payload["Record_Status"]}');
      debugPrint('Timestamp: ${DateTime.now().toIso8601String()}');

      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      debugPrint('=== API RESPONSE RECEIVED ===');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Headers:');
      response.headers.forEach((key, value) => debugPrint('   $key: $value'));
      debugPrint('Response Body Length: ${response.body.length}');
      debugPrint('Response Body: ${response.body}');
      debugPrint('Response Time: ${DateTime.now().toIso8601String()}');
      debugPrint('=============================');

      if (response.body.isEmpty) {
        return {'success': false, 'message': 'Empty response from server'};
      }

      // ✅ ENHANCED ERROR DETECTION
      if (response.body.contains('ORA-01400') || response.body.contains('cannot insert NULL')) {
        debugPrint('❌ DATABASE NULL CONSTRAINT ERROR DETECTED');
        debugPrint('This suggests a required field is missing or null');
        debugPrint('Check if Record_Status or other required fields are properly set');
        return {'success': false, 'message': 'Session expired or required field missing. Please login again.', 'type': 'session_error'};
      }

      try {
        final responseData = jsonDecode(response.body);
        
        if (response.statusCode == 200 || response.statusCode == 201) {
          if (responseData is Map<String, dynamic>) {
            String message = responseData['message']?.toString() ?? '';
            
            // ✅ CRITICAL DEBUG: Analyze what the API actually saved
            debugPrint('=== ANALYZING API RESPONSE DATA ===');
            debugPrint('Response type: ${responseData.runtimeType}');
            debugPrint('Response message: $message');
            debugPrint('Response contains data key: ${responseData.containsKey('data')}');
            
            if (responseData.containsKey('data')) {
              final responseDataContent = responseData['data'];
              debugPrint('Response data type: ${responseDataContent.runtimeType}');
              debugPrint('Response data: $responseDataContent');
              
              if (responseDataContent is Map<String, dynamic>) {
                debugPrint('Data keys: ${responseDataContent.keys.toList()}');
                if (responseDataContent.containsKey('Record_Status')) {
                  debugPrint('🎯 FOUND: API returned Record_Status: ${responseDataContent['Record_Status']}');
                  debugPrint('🎯 SENT: We sent Record_Status: ${payload["Record_Status"]}');
                  debugPrint('🎯 MATCH: ${responseDataContent['Record_Status'] == payload["Record_Status"] ? "✅ YES" : "❌ NO - VALUES DIFFER!"}');
                } else {
                  debugPrint('⚠️  Record_Status NOT found in response data');
                  debugPrint('Available fields in response: ${responseDataContent.keys.toList()}');
                }
              }
            } else {
              debugPrint('⚠️  No data object in response');
            }
            
            // ✅ Check for any Record_Status mention anywhere in the response
            final responseString = response.body.toLowerCase();
            if (responseString.contains('record_status') || responseString.contains('recordstatus')) {
              debugPrint('🔍 FOUND Record_Status mention in response body');
              // Extract context around Record_Status
              final lines = response.body.split('\n');
              for (var line in lines) {
                if (line.toLowerCase().contains('record_status') || line.toLowerCase().contains('recordstatus')) {
                  debugPrint('   Context: $line');
                }
              }
            } else {
              debugPrint('❓ No Record_Status mention found anywhere in response');
            }
            debugPrint('=================================');
            
            if (message.toLowerCase().contains('created successfully') ||
                message.toLowerCase().contains('client created') ||
                message.toLowerCase().contains('success')) {
              
              // ✅ SUCCESS: But log the discrepancy if found
              if (responseData.containsKey('data') && 
                  responseData['data'] is Map<String, dynamic> &&
                  responseData['data']['Record_Status'] != null &&
                  responseData['data']['Record_Status'] != payload['Record_Status']) {
                debugPrint('🚨 ALERT: Record_Status was changed by the server!');
                debugPrint('   Sent: ${payload['Record_Status']}');
                debugPrint('   Received: ${responseData['data']['Record_Status']}');
                debugPrint('   This indicates the backend is overriding the value');
              }
              
              return {'success': true, 'message': message, 'data': responseData};
            } 
            else if (message.toLowerCase().contains('already available') ||
                    message.toLowerCase().contains('already exists') ||
                    message.toLowerCase().contains('duplicate')) {
              return {'success': false, 'message': message, 'type': 'duplicate'};
            }
            else {
              debugPrint('⚠️  Unrecognized success pattern in message: $message');
              return {'success': false, 'message': message.isNotEmpty ? message : 'Unknown response from server'};
            }
          } else {
            debugPrint('⚠️  Response data is not a Map: ${responseData.runtimeType}');
            debugPrint('   Response data: $responseData');
          }
          return {'success': true, 'message': 'Client created successfully'};
        } else {
          debugPrint('❌ HTTP ERROR: Status ${response.statusCode}');
          return _handleHttpError(response, 'Create client');
        }
      } catch (jsonError) {
        debugPrint('❌ JSON PARSE ERROR: $jsonError');
        debugPrint('   Raw response body: ${response.body}');
        
        if (response.body.contains('ORA-') || response.body.contains('ERROR')) {
          return {'success': false, 'message': 'Database error: Please logout and login again.'};
        }
        return {'success': false, 'message': 'Invalid server response format.'};
      }
    } on http.ClientException catch (e) {
      debugPrint('❌ CLIENT EXCEPTION: $e');
      return {'success': false, 'message': 'Network connection error. Please check your internet connection.'};
    } catch (e) {
      debugPrint('❌ GENERAL EXCEPTION: $e');
      debugPrint('   Exception type: ${e.runtimeType}');
      debugPrint('   Stack trace: ${StackTrace.current}');
      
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

  // ========== ENHANCED DASHBOARD & ANALYTICS METHODS ==========

  // ✅ REWRITTEN: Get call data using the new unified call fetching
  Future<List<Map<String, dynamic>>> getCallData({bool forceRefresh = false}) async {
    await loadSession();
    
    if (!hasValidSession) {
      return _generateMockCallData();
    }

    try {
      final now = DateTime.now();
      final weekStart = _getSundayWeekStart(now);
      return await getWeeklyCallData(weekStart, forceRefresh: forceRefresh);
    } catch (e) {
      debugPrint('Error getCallData: $e');
      return _generateMockCallData();
    }
  }

  // ✅ COMPLETELY REWRITTEN: Uses new unified call fetching with batch optimization
  Future<List<Map<String, dynamic>>> getWeeklyCallData(
    DateTime weekStart, {
    bool forceRefresh = false,
  }) async {
    try {
      await loadSession();
      
      if (!hasValidSession) {
        return _generateMockWeeklyData(weekStart);
      }

      final normalizedWeekStart = _getSundayWeekStart(weekStart);
      final weekEnd = normalizedWeekStart.add(const Duration(days: 6));
      
      debugPrint('🗓️  WEEKLY CALL DATA REQUEST');
      debugPrint('Week Start (Sunday): $normalizedWeekStart');
      debugPrint('Week End (Saturday): $weekEnd');
      debugPrint('Force Refresh: $forceRefresh');

      // ✅ Use batch fetching for better performance
      final dailyCounts = await getCallCountsForDateRange(
        normalizedWeekStart,
        weekEnd,
        forceRefresh: forceRefresh,
      );

      debugPrint('📊 Batch call counts result: ${dailyCounts.length} days with data');

      final now = DateTime.now();
      final normalizedNow = DateTime(now.year, now.month, now.day);

      // ✅ Generate weekly data with proper Sunday-to-Saturday order
      final weeklyData = List.generate(7, (index) {
        final date = normalizedWeekStart.add(Duration(days: index));
        final normalizedDate = DateTime(date.year, date.month, date.day);
        final isToday = normalizedDate.isAtSameMomentAs(normalizedNow);
        final dayOfWeek = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index];
        final callCount = dailyCounts[normalizedDate] ?? 0;
        
        debugPrint('Index $index: $dayOfWeek ($normalizedDate) = $callCount calls, isToday: $isToday');
        
        return {
          'date': date.toIso8601String(),
          'day': dayOfWeek,
          'calls': callCount,
          'isToday': isToday,
          'isPastOrToday': normalizedDate.isBefore(normalizedNow.add(Duration(days: 1))),
          'normalizedDate': normalizedDate,
        };
      });

      debugPrint('✅ WEEKLY DATA GENERATED');
      int totalCalls = 0;
      for (var day in weeklyData) {
        final calls = day['calls'] as int;
        totalCalls += calls;
        debugPrint('${day['day']}: $calls calls (${day['date']?.toString().split('T')[0]})');
      }
      debugPrint('Total weekly calls: $totalCalls');

      return weeklyData;
    } catch (e) {
      debugPrint('❌ Error in getWeeklyCallData: $e');
      return _generateMockWeeklyData(weekStart);
    }
  }

  // ✅ REWRITTEN: Uses batch fetching for better performance
  Future<Map<DateTime, int>> getDailyCallData(
    DateTime month, {
    bool forceRefresh = false,
  }) async {
    await loadSession();
    
    if (!hasValidSession) {
      return _generateMockDailyCallData(month);
    }

    try {
      final monthStart = DateTime(month.year, month.month, 1);
      final monthEnd = DateTime(month.year, month.month + 1, 0);
      
      debugPrint('📅 MONTHLY CALL DATA REQUEST');
      debugPrint('Month: ${month.year}-${month.month.toString().padLeft(2, '0')}');
      debugPrint('Range: $monthStart to $monthEnd');
      debugPrint('Force Refresh: $forceRefresh');
      
      // ✅ Use batch fetching
      final dailyCounts = await getCallCountsForDateRange(
        monthStart,
        monthEnd,
        forceRefresh: forceRefresh,
      );

      debugPrint('📊 Monthly data: ${dailyCounts.length} days with calls');
      
      // Filter to ensure only the target month
      final filteredCounts = <DateTime, int>{};
      dailyCounts.forEach((date, count) {
        if (date.year == month.year && date.month == month.month) {
          filteredCounts[date] = count;
          debugPrint('${date.day}/${date.month}/${date.year}: $count calls');
        }
      });

      debugPrint('✅ Filtered monthly data: ${filteredCounts.length} days');
      
      return filteredCounts;
    } catch (e) {
      debugPrint('❌ Error in getDailyCallData: $e');
      return _generateMockDailyCallData(month);
    }
  }

  // ✅ CRITICAL FIX: Get call details using same method as chart data
  Future<List<Map<String, dynamic>>> getCallDetailsForDate(
    DateTime date, {
    bool forceRefresh = false,
  }) async {
    try {
      debugPrint('🎯 GET CALL DETAILS FOR DATE');
      debugPrint('Target Date: $date');
      debugPrint('Force Refresh: $forceRefresh');

      // ✅ CRITICAL FIX: Use same method as chart data for consistency
      final calls = await getCallsForDate(date, forceRefresh: forceRefresh);
      
      debugPrint('✅ Retrieved ${calls.length} call details for ${date.toIso8601String().split('T')[0]}');
      
      // Enhanced call details with additional processing
      final detailedCalls = calls.map((call) {
        return {
          ...call,
          'parsedDate': _parseCallDate(call['call_date'] ?? call['date'] ?? call['Date']),
          'displayDate': formatDateForDisplay(call['call_date']?.toString() ?? call['date']?.toString()),
          'clientName': call['client_name'] ?? call['Client'] ?? call['client'] ?? 'Unknown',
        };
      }).toList();

      // Sort by time if available
      detailedCalls.sort((a, b) {
        final timeA = a['call_time']?.toString() ?? a['time']?.toString() ?? '00:00';
        final timeB = b['call_time']?.toString() ?? b['time']?.toString() ?? '00:00';
        return timeA.compareTo(timeB);
      });

      return detailedCalls;
    } catch (e) {
      debugPrint('❌ Error in getCallDetailsForDate: $e');
      return [];
    }
  }

  // ✅ FOLLOW-UP DATA FOR DASHBOARD - Updated for your API structure
  Future<List<Map<String, dynamic>>> getFollowupData({bool forceRefresh = false}) async {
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
      
      debugPrint('📋 FOLLOWUP DATA REQUEST');
      debugPrint('Range: $threeMonthsAgo to $threeMonthsAhead');
      
      final followups = await getFollowups(
        fromDate: threeMonthsAgo.toIso8601String(),
        toDate: threeMonthsAhead.toIso8601String(),
      );

      debugPrint('📋 Raw followups fetched: ${followups.length}');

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

      debugPrint('✅ Transformed followups: ${transformedFollowups.length}');
      for (var followup in transformedFollowups.take(3)) {
        debugPrint('${followup['clientName']} - ${followup['originalDate']}');
      }

      return transformedFollowups;
    } catch (e) {
      debugPrint('❌ Error getFollowupData: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getTodayFollowups({bool forceRefresh = false}) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      debugPrint('📅 Getting today\'s followups for: $today');
      
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
      final todayFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          return followupDay.isAtSameMomentAs(today);
        } catch (e) {
          return false;
        }
      }).toList();

      debugPrint('✅ Today\'s followups: ${todayFollowups.length}');

      todayFollowups.sort((a, b) {
        final timeA = a['time']?.toString() ?? '00:00';
        final timeB = b['time']?.toString() ?? '00:00';
        return timeA.compareTo(timeB);
      });

      return todayFollowups;
    } catch (e) {
      debugPrint('❌ Error getTodayFollowups: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getOverdueFollowups({bool forceRefresh = false}) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      debugPrint('⚠️  Getting overdue followups before: $today');
      
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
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

      debugPrint('⚠️  Overdue followups: ${overdueFollowups.length}');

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
      debugPrint('❌ Error getOverdueFollowups: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getUpcomingFollowups({
    int days = 7,
    bool forceRefresh = false,
  }) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final futureDate = today.add(Duration(days: days));
      
      debugPrint('📅 Getting upcoming followups: $today to $futureDate');
      
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
      final upcomingFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          return followupDay.isAfter(today) && followupDay.isBefore(futureDate);
        } catch (e) {
          return false;
        }
      }).toList();

      debugPrint('📅 Upcoming followups: ${upcomingFollowups.length}');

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
      debugPrint('❌ Error getUpcomingFollowups: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getFollowupStats({bool forceRefresh = false}) async {
    try {
      debugPrint('📊 Getting followup statistics...');
      
      final results = await Future.wait([
        getTodayFollowups(forceRefresh: forceRefresh),
        getOverdueFollowups(forceRefresh: forceRefresh), 
        getUpcomingFollowups(forceRefresh: forceRefresh),
      ]);

      final todayItems = results[0];
      final overdueItems = results[1];
      final upcomingItems = results[2];

      final stats = {
        'today': todayItems.length,
        'overdue': overdueItems.length,
        'upcoming': upcomingItems.length,
        'total': todayItems.length + overdueItems.length + upcomingItems.length,
        'todayItems': todayItems.take(3).toList(),
        'overdueItems': overdueItems.take(3).toList(),
        'upcomingItems': upcomingItems.take(3).toList(),
      };

      debugPrint('📊 Followup stats: Today=${stats['today']}, Overdue=${stats['overdue']}, Upcoming=${stats['upcoming']}');

      return stats;
    } catch (e) {
      debugPrint('❌ Error getFollowupStats: $e');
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

  Future<Map<String, dynamic>> getCallAnalytics({bool forceRefresh = false}) async {
    try {
      debugPrint('📈 Getting call analytics...');
      
      final callData = await getCallData(forceRefresh: forceRefresh);
      
      int totalCalls = 0;
      int todayCalls = 0;
      String bestDay = 'N/A';
      int maxCalls = 0;
      
      for (var day in callData) {
        final calls = day['calls'] as int? ?? 0;
        totalCalls += calls;
        
        if ((day['isToday'] as bool? ?? false) == true) {
          todayCalls = calls;
        }
        
        if (calls > maxCalls) {
          maxCalls = calls;
          bestDay = day['day'] as String? ?? 'N/A';
        }
      }
      
      double averageCalls = totalCalls > 0 ? totalCalls / 7.0 : 0.0;
      
      final analytics = {
        'totalWeekly': totalCalls,
        'todayCalls': todayCalls,
        'averageDaily': averageCalls,
        'weeklyData': callData,
        'bestDay': bestDay,
        'maxDailyCalls': maxCalls,
        'performance': _getCallPerformance(todayCalls, averageCalls),
        'trend': _getCallTrend(callData),
      };

      debugPrint('📈 Call analytics: Total=$totalCalls, Today=$todayCalls, Avg=${averageCalls.toStringAsFixed(1)}, Best=$bestDay');

      return analytics;
    } catch (e) {
      debugPrint('❌ Error getCallAnalytics: $e');
      return {
        'totalWeekly': 0,
        'todayCalls': 0,
        'averageDaily': 0.0,
        'weeklyData': [],
        'bestDay': 'N/A',
        'maxDailyCalls': 0,
        'performance': 'Unknown',
        'trend': 'Unknown',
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
      
      if (ratio >= 1.5) return 'Excellent';
      if (ratio >= 1.2) return 'Very Good';
      if (ratio >= 1.0) return 'Good';
      if (ratio >= 0.8) return 'Average';
      if (ratio >= 0.5) return 'Below Average';
      return 'Poor';
    } catch (e) {
      return 'Unknown';
    }
  }

  // ✅ FIXED: Get call trend analysis
  String _getCallTrend(List<Map<String, dynamic>> callData) {
    if (callData.length < 4) return 'Unknown';
    
    try {
      // Filter to only past or today data
      final pastDays = callData.where((day) => day['isPastOrToday'] == true).toList();
      if (pastDays.length < 4) return 'Unknown';
      
      // Compare first half vs second half of the week
      final midPoint = pastDays.length ~/ 2;
      final firstHalf = pastDays.sublist(0, midPoint);
      final secondHalf = pastDays.sublist(midPoint);
      
      final firstHalfSum = firstHalf.fold<int>(0, (sum, day) => sum + (day['calls'] as int));
      final secondHalfSum = secondHalf.fold<int>(0, (sum, day) => sum + (day['calls'] as int));
      
      // Calculate average per day for comparison
      final firstHalfAvg = firstHalf.isNotEmpty ? firstHalfSum / firstHalf.length : 0.0;
      final secondHalfAvg = secondHalf.isNotEmpty ? secondHalfSum / secondHalf.length : 0.0;
      
      if (secondHalfAvg > firstHalfAvg * 1.1) return 'Increasing';
      if (secondHalfAvg < firstHalfAvg * 0.9) return 'Decreasing';
      return 'Stable';
    } catch (e) {
      debugPrint('Error calculating call trend: $e');
      return 'Unknown';
    }
  }

  Future<Map<String, dynamic>> getDashboardSummary({bool forceRefresh = false}) async {
    try {
      debugPrint('📊 Getting complete dashboard summary...');
      
      final results = await Future.wait([
        getFollowupStats(forceRefresh: forceRefresh),
        getCallAnalytics(forceRefresh: forceRefresh),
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
          'isOnline': true,
          'sessionValid': hasValidSession,
        }
      };

      debugPrint('✅ Dashboard summary generated successfully');

      return summary;
    } catch (e) {
      debugPrint('❌ Error getDashboardSummary: $e');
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
          'isOnline': false,
          'sessionValid': hasValidSession,
        }
      };
    }
  }

  // ========== ENHANCED REFRESH METHODS ==========

  Future<void> refreshFollowupData({bool force = true}) async {
    try {
      debugPrint('🔄 Refreshing follow-up data...');
      await getFollowupData(forceRefresh: force);
      notifyListeners();
      debugPrint('✅ Follow-up data refreshed');
    } catch (e) {
      debugPrint('❌ Error refreshing follow-up data: $e');
    }
  }

  Future<void> refreshCallData({bool force = true}) async {
    try {
      debugPrint('🔄 Refreshing call data...');
      if (force) _clearCallCache();
      await getCallData(forceRefresh: force);
      notifyListeners();
      debugPrint('✅ Call data refreshed');
    } catch (e) {
      debugPrint('❌ Error refreshing call data: $e');
    }
  }

  Future<void> refreshDashboard({bool force = true}) async {
    try {
      debugPrint('🔄 Refreshing complete dashboard...');
      
      if (force) _clearCallCache();
      
      await Future.wait([
        refreshFollowupData(force: force),
        refreshCallData(force: force),
      ]);
      
      debugPrint('✅ Dashboard refreshed successfully');
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error refreshing dashboard: $e');
    }
  }

  // ✅ NEW: Batch operations for efficiency
  Future<Map<String, List<Map<String, dynamic>>>> batchFetchDashboardData({
    bool forceRefresh = false,
    DateTime? specificWeek,
    DateTime? specificMonth,
  }) async {
    try {
      debugPrint('🚀 Starting batch dashboard data fetch...');
      final stopwatch = Stopwatch()..start();
      
      final results = <String, List<Map<String, dynamic>>>{};
      
      // Parallel fetch of all dashboard data
      final futures = <String, Future<List<Map<String, dynamic>>>>{
        'weeklyCallData': getWeeklyCallData(
          specificWeek ?? DateTime.now(),
          forceRefresh: forceRefresh,
        ),
        'followupData': getFollowupData(forceRefresh: forceRefresh),
        'todayFollowups': getTodayFollowups(forceRefresh: forceRefresh),
        'overdueFollowups': getOverdueFollowups(forceRefresh: forceRefresh),
        'upcomingFollowups': getUpcomingFollowups(forceRefresh: forceRefresh),
      };
      
      // Add monthly data if specific month is requested
      if (specificMonth != null) {
        final monthlyData = await getDailyCallData(specificMonth, forceRefresh: forceRefresh);
        results['monthlyCallData'] = monthlyData.entries.map((entry) => {
          'date': entry.key.toIso8601String(),
          'calls': entry.value,
        }).toList();
      }
      
      // Wait for all futures to complete
      final batchResults = await Future.wait(futures.values);
      final keys = futures.keys.toList();
      
      for (int i = 0; i < keys.length; i++) {
        results[keys[i]] = batchResults[i];
      }
      
      stopwatch.stop();
      
      debugPrint('✅ Batch fetch completed in ${stopwatch.elapsedMilliseconds}ms');
      debugPrint('   Weekly calls: ${results['weeklyCallData']?.length ?? 0}');
      debugPrint('   Follow-ups: ${results['followupData']?.length ?? 0}');
      debugPrint('   Today: ${results['todayFollowups']?.length ?? 0}');
      debugPrint('   Overdue: ${results['overdueFollowups']?.length ?? 0}');
      debugPrint('   Upcoming: ${results['upcomingFollowups']?.length ?? 0}');
      
      return results;
      
    } catch (e) {
      debugPrint('❌ Error in batch dashboard data fetch: $e');
      return {};
    }
  }

  // ✅ NEW: Smart refresh strategy
  Future<void> smartRefresh({
    bool forceAll = false,
    List<String>? specificSections,
  }) async {
    try {
      debugPrint('🧠 Starting smart refresh...');
      
      if (forceAll || specificSections == null) {
        await refreshDashboard(force: true);
        return;
      }
      
      // Selective refresh based on sections
      final refreshTasks = <Future<void>>[];
      
      if (specificSections.contains('calls')) {
        refreshTasks.add(refreshCallData(force: true));
      }
      
      if (specificSections.contains('followups')) {
        refreshTasks.add(refreshFollowupData(force: true));
      }
      
      if (refreshTasks.isNotEmpty) {
        await Future.wait(refreshTasks);
        notifyListeners();
      }
      
      debugPrint('✅ Smart refresh completed for sections: ${specificSections.join(", ")}');
      
    } catch (e) {
      debugPrint('❌ Error in smart refresh: $e');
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
    final weekStart = _getSundayWeekStart(now);
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final normalizedNow = DateTime(now.year, now.month, now.day);
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final isToday = normalizedDate.isAtSameMomentAs(normalizedNow);
      final dayOfWeek = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index];
      
      int callCount;
      if (index == 0 || index == 6) { // Sunday and Saturday
        callCount = isToday ? 3 : (2 + (now.millisecond % 3));
      } else { // Weekdays
        callCount = isToday ? 12 : (8 + (index * 2) + (now.millisecond % 5));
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
    final normalizedWeekStart = _getSundayWeekStart(weekStart);
    final normalizedNow = DateTime(now.year, now.month, now.day);
    
    return List.generate(7, (index) {
      final date = normalizedWeekStart.add(Duration(days: index));
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final isToday = normalizedDate.isAtSameMomentAs(normalizedNow);
      final dayOfWeek = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index];
      
      int callCount = 0;
      if (normalizedDate.isBefore(normalizedNow.add(Duration(days: 1)))) {
        if (index == 0 || index == 6) { // Sunday and Saturday
          callCount = isToday ? 3 : (1 + (date.day % 3));
        } else { // Weekdays
          callCount = isToday ? 12 : (8 + (index * 2) + (date.day % 5));
        }
      }
      
      return {
        'date': date.toIso8601String(),
        'day': dayOfWeek,
        'calls': callCount,
        'isToday': isToday,
        'isPastOrToday': normalizedDate.isBefore(normalizedNow.add(Duration(days: 1))),
      };
    });
  }

  Map<DateTime, int> _generateMockDailyCallData(DateTime month) {
    final Map<DateTime, int> data = {};
    final now = DateTime.now();
    final normalizedNow = DateTime(now.year, now.month, now.day);
    
    for (int day = 1; day <= DateTime(month.year, month.month + 1, 0).day; day++) {
      final date = DateTime(month.year, month.month, day);
      final normalizedDate = DateTime(date.year, date.month, date.day);
      
      if (normalizedDate.isBefore(normalizedNow.add(Duration(days: 1)))) {
        int callCount = 0;
        final sundayWeekdayIndex = _getSundayWeekdayIndex(normalizedDate);
        
        if (sundayWeekdayIndex >= 1 && sundayWeekdayIndex <= 5) { // Monday-Friday
          callCount = 5 + (day % 10) + ((date.hashCode % 8).abs());
        } else { // Sunday and Saturday
          callCount = (day % 4) + ((date.hashCode % 3).abs());
        }
        
        callCount = callCount.clamp(0, 20);
        
        if (callCount > 0) {
          data[normalizedDate] = callCount;
        }
      }
    }
    
    return data;
  }

  // ========== ADDITIONAL HELPER METHODS ==========

  void clearCache() {
    _clearCallCache();
    notifyListeners();
    debugPrint('✅ All caches cleared');
  }

  Map<String, dynamic> getCacheInfo() {
    return {
      'callDataCache': {
        'entries': _callDataCache.length,
        'keys': _callDataCache.keys.toList(),
        'lastFetch': _lastCallDataFetch?.toIso8601String() ?? 'Never',
        'memoryUsage': _calculateCacheMemoryUsage(),
      },
      'sessionInfo': {
        'valid': hasValidSession,
        'userId': userId ?? 'None',
        'employeeRefId': employeeRefId ?? 'None',
        'companyRef': companyRef ?? 'None',
      },
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  int _calculateCacheMemoryUsage() {
    try {
      int totalEntries = 0;
      _callDataCache.forEach((key, value) {
        totalEntries += value.length;
      });
      return totalEntries;
    } catch (e) {
      return 0;
    }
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

  Map<String, dynamic> getPerformanceInsights() {
    return {
      'salesPersonName': salesPersonName ?? 'Unknown',
      'companyName': companyName ?? 'Unknown',
      'branchName': branchName ?? 'Unknown',
      'sessionActive': hasValidSession,
      'lastActivity': DateTime.now().toIso8601String(),
      'appVersion': '1.0.0',
      'cacheStatus': {
        'callDataCached': _callDataCache.isNotEmpty,
        'lastFetch': _lastCallDataFetch?.toIso8601String() ?? 'Never',
        'cacheKeys': _callDataCache.keys.length,
      },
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

  Future<Map<String, dynamic>> getSyncStatus() async {
    try {
      final isConnected = await checkNetworkConnectivity();
      
      return {
        'isOnline': isConnected,
        'lastSync': DateTime.now().toIso8601String(),
        'sessionValid': hasValidSession,
        'dataLoaded': true,
        'syncInProgress': false,
        'cacheInfo': {
          'callDataCached': _callDataCache.isNotEmpty,
          'cacheEntries': _callDataCache.length,
          'lastFetch': _lastCallDataFetch?.toIso8601String() ?? 'Never',
        },
      };
    } catch (e) {
      debugPrint('Error getting sync status: $e');
      return {
        'isOnline': false,
        'lastSync': 'Never',
        'sessionValid': false,
        'dataLoaded': false,
        'syncInProgress': false,
        'cacheInfo': {
          'callDataCached': false,
          'cacheEntries': 0,
          'lastFetch': 'Never',
        },
      };
    }
  }

  // ✅ NEW: Enhanced data validation methods
  bool isValidCallData(Map<String, dynamic> call) {
    try {
      // Check if call has required fields
      final hasClientName = call.containsKey('client_name') || 
                           call.containsKey('Client') || 
                           call.containsKey('client');
      
      final hasCallDate = call.containsKey('call_date') || 
                         call.containsKey('date') || 
                         call.containsKey('Date');
      
      if (!hasClientName || !hasCallDate) {
        debugPrint('⚠️  Invalid call data: missing required fields');
        return false;
      }
      
      // Validate date format
      final dateStr = call['call_date']?.toString() ?? 
                     call['date']?.toString() ?? 
                     call['Date']?.toString() ?? '';
      
      if (dateStr.isEmpty) {
        debugPrint('⚠️  Invalid call data: empty date');
        return false;
      }
      
      final parsedDate = _parseCallDate(dateStr);
      if (parsedDate == null) {
        debugPrint('⚠️  Invalid call data: unparseable date format: $dateStr');
        return false;
      }
      
      return true;
    } catch (e) {
      debugPrint('❌ Error validating call data: $e');
      return false;
    }
  }

  List<Map<String, dynamic>> filterValidCallData(List<Map<String, dynamic>> calls) {
    try {
      final validCalls = calls.where((call) => isValidCallData(call)).toList();
      
      if (validCalls.length != calls.length) {
        final invalidCount = calls.length - validCalls.length;
        debugPrint('⚠️  Filtered out $invalidCount invalid call entries');
      }
      
      return validCalls;
    } catch (e) {
      debugPrint('❌ Error filtering call data: $e');
      return calls;
    }
  }

  // ✅ NEW: Data consistency methods
  Future<Map<String, dynamic>> validateDataConsistency({
    DateTime? specificDate,
    bool detailed = false,
  }) async {
    try {
      debugPrint('🔍 Starting data consistency validation...');
      
      final results = <String, dynamic>{
        'timestamp': DateTime.now().toIso8601String(),
        'checks': {},
        'issues': [],
        'summary': {},
      };
      
      // Test 1: Session validation
      results['checks']['session'] = {
        'valid': hasValidSession,
        'userId': userId != null && userId!.isNotEmpty,
        'employeeRefId': employeeRefId != null && employeeRefId!.isNotEmpty,
        'companyRef': companyRef != null && companyRef!.isNotEmpty,
      };
      
      if (!hasValidSession) {
        results['issues'].add('Invalid session detected');
      }
      
      if (hasValidSession) {
        // Test 2: API connectivity
        try {
          final testCalls = await getCalls(
            fromDate: DateTime.now().subtract(Duration(days: 1)).toIso8601String(),
            toDate: DateTime.now().toIso8601String(),
            forceRefresh: true,
            enableCache: false,
          );
          
          results['checks']['api'] = {
            'accessible': true,
            'responseReceived': testCalls.isNotEmpty,
            'dataFormat': testCalls.isNotEmpty ? isValidCallData(testCalls.first) : true,
          };
          
          if (detailed && testCalls.isNotEmpty) {
            results['checks']['sampleData'] = {
              'totalCalls': testCalls.length,
              'firstCall': testCalls.first,
              'validEntries': filterValidCallData(testCalls).length,
            };
          }
          
        } catch (e) {
          results['checks']['api'] = {
            'accessible': false,
            'error': e.toString(),
          };
          results['issues'].add('API connectivity issue: $e');
        }
        
        // Test 3: Date-specific validation if requested
        if (specificDate != null) {
          try {
            final specificCalls = await getCallsForDate(specificDate, forceRefresh: true);
            final expectedCount = await getCallCountForDate(specificDate, forceRefresh: true);
            
            results['checks']['specificDate'] = {
              'date': specificDate.toIso8601String(),
              'callsFound': specificCalls.length,
              'expectedCount': expectedCount,
              'consistent': specificCalls.length == expectedCount,
            };
            
            if (specificCalls.length != expectedCount) {
              results['issues'].add('Date-specific count mismatch: expected $expectedCount, got ${specificCalls.length}');
            }
            
          } catch (e) {
            results['checks']['specificDate'] = {
              'date': specificDate.toIso8601String(),
              'error': e.toString(),
            };
            results['issues'].add('Date-specific validation failed: $e');
          }
        }
      }
      
      // Generate summary
      final totalChecks = results['checks'].length;
      final totalIssues = (results['issues'] as List).length;
      final healthScore = totalChecks > 0 ? ((totalChecks - totalIssues) / totalChecks * 100) : 0;
      
      results['summary'] = {
        'totalChecks': totalChecks,
        'totalIssues': totalIssues,
        'healthScore': healthScore.round(),
        'status': healthScore >= 80 ? 'Good' : (healthScore >= 60 ? 'Fair' : 'Poor'),
      };
      
      debugPrint('✅ Data consistency check completed: ${results['summary']['status']} (${results['summary']['healthScore']}%)');
      
      return results;
      
    } catch (e) {
      debugPrint('❌ Error during data consistency validation: $e');
      return {
        'timestamp': DateTime.now().toIso8601String(),
        'error': e.toString(),
        'checks': {},
        'issues': ['Validation process failed: $e'],
        'summary': {
          'totalChecks': 0,
          'totalIssues': 1,
          'healthScore': 0,
          'status': 'Failed',
        },
      };
    }
  }

  // ✅ NEW: Performance monitoring
  Future<Map<String, dynamic>> getPerformanceMetrics() async {
    final stopwatch = Stopwatch()..start();
    
    try {
      debugPrint('📊 Collecting performance metrics...');
      
      // Measure API response time
      final apiStopwatch = Stopwatch()..start();
      final testCalls = await getCalls(
        fromDate: DateTime.now().subtract(Duration(days: 1)).toIso8601String(),
        toDate: DateTime.now().toIso8601String(),
        enableCache: false,
      );
      apiStopwatch.stop();
      
      // Measure cache performance
      final cacheStopwatch = Stopwatch()..start();
      await getCalls(
        fromDate: DateTime.now().subtract(Duration(days: 1)).toIso8601String(),
        toDate: DateTime.now().toIso8601String(),
        enableCache: true,
      );
      cacheStopwatch.stop();
      
      stopwatch.stop();
      
      final metrics = {
        'timestamp': DateTime.now().toIso8601String(),
        'apiResponse': {
          'timeMs': apiStopwatch.elapsedMilliseconds,
          'callsReturned': testCalls.length,
          'avgTimePerCall': testCalls.isNotEmpty ? apiStopwatch.elapsedMilliseconds / testCalls.length : 0,
        },
        'cachePerformance': {
          'timeMs': cacheStopwatch.elapsedMilliseconds,
          'speedupFactor': apiStopwatch.elapsedMilliseconds > 0 
              ? (apiStopwatch.elapsedMilliseconds / cacheStopwatch.elapsedMilliseconds).toStringAsFixed(2)
              : '0',
        },
        'totalProcessingTime': stopwatch.elapsedMilliseconds,
        'cacheInfo': getCacheInfo(),
        'sessionInfo': {
          'valid': hasValidSession,
          'activeTime': DateTime.now().toIso8601String(),
        },
      };
      
      debugPrint('📊 Performance metrics collected in ${stopwatch.elapsedMilliseconds}ms');
      
      return metrics;
      
    } catch (e) {
      stopwatch.stop();
      debugPrint('❌ Error collecting performance metrics: $e');
      
      return {
        'timestamp': DateTime.now().toIso8601String(),
        'error': e.toString(),
        'totalProcessingTime': stopwatch.elapsedMilliseconds,
        'cacheInfo': getCacheInfo(),
      };
    }
  }

  // ✅ NEW: Data export functionality
  Map<String, dynamic> exportDashboardData({
    bool includeCache = false,
    bool includeMetrics = false,
  }) {
    try {
      final exportData = <String, dynamic>{
        'timestamp': DateTime.now().toIso8601String(),
        'userInfo': {
          'salesPersonName': salesPersonName,
          'companyName': companyName,
          'branchName': branchName,
          'userId': userId,
          'employeeRefId': employeeRefId,
          'companyRef': companyRef,
        },
        'sessionInfo': {
          'valid': hasValidSession,
          'themeMode': _themeMode.name,
        },
      };
      
      if (includeCache) {
        exportData['cacheInfo'] = getCacheInfo();
        exportData['cacheData'] = {
          'callDataKeys': _callDataCache.keys.toList(),
          'lastFetch': _lastCallDataFetch?.toIso8601String(),
        };
      }
      
      if (includeMetrics) {
        exportData['appInfo'] = getAppInfo();
        exportData['performanceInsights'] = getPerformanceInsights();
      }
      
      debugPrint('📤 Dashboard data exported');
      
      return exportData;
      
    } catch (e) {
      debugPrint('❌ Error exporting dashboard data: $e');
      return {
        'error': e.toString(),
        'timestamp': DateTime.now().toIso8601String(),
      };
    }
  }

  // ✅ NEW: Health check method
  Future<Map<String, dynamic>> healthCheck() async {
    try {
      debugPrint('🏥 Running health check...');
      
      final healthData = <String, dynamic>{
        'timestamp': DateTime.now().toIso8601String(),
        'status': 'running',
        'checks': {},
      };
      
      // Check 1: Session health
      healthData['checks']['session'] = hasValidSession;
      
      // Check 2: Network connectivity
      healthData['checks']['network'] = await checkNetworkConnectivity();
      
      // Check 3: API availability
      try {
        final testResponse = await getCalls(
          fromDate: DateTime.now().toIso8601String(),
          toDate: DateTime.now().toIso8601String(),
          enableCache: false,
        );
        healthData['checks']['api'] = true;
      } catch (e) {
        healthData['checks']['api'] = false;
        healthData['apiError'] = e.toString();
      }
      
      // Check 4: Cache status
      healthData['checks']['cache'] = _callDataCache.isNotEmpty;
      
      // Overall status
      final passedChecks = (healthData['checks'] as Map<String, dynamic>)
          .values
          .where((check) => check == true)
          .length;
      final totalChecks = (healthData['checks'] as Map<String, dynamic>).length;
      
      healthData['score'] = (passedChecks / totalChecks * 100).round();
      healthData['status'] = healthData['score'] >= 75 ? 'healthy' : 'warning';
      
      if (healthData['score'] < 50) {
        healthData['status'] = 'critical';
      }
      
      debugPrint('🏥 Health check completed: ${healthData['status']} (${healthData['score']}%)');
      
      return healthData;
      
    } catch (e) {
      debugPrint('❌ Health check failed: $e');
      return {
        'timestamp': DateTime.now().toIso8601String(),
        'status': 'failed',
        'error': e.toString(),
        'score': 0,
      };
    }
  }

  Future<Map<String, dynamic>> getWeeklyCallSummary({bool forceRefresh = false}) async {
    try {
      final callData = await getCallData(forceRefresh: forceRefresh);
      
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

  Future<Map<String, int>> getFollowupPriorityBreakdown({bool forceRefresh = false}) async {
    try {
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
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

  Future<Map<String, int>> getActivityTypeBreakdown({bool forceRefresh = false}) async {
    try {
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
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

  @override
  void dispose() {
    debugPrint('🗑️  DataService disposed');
    _clearCallCache();
    super.dispose();
  }
}

// ✅ NEW: Extension methods for additional functionality
extension DataServiceExtensions on DataService {
  
  /// Quick access to formatted current week data
  Future<String> getCurrentWeekSummary() async {
    try {
      final weekData = await getCallData();
      final totalCalls = weekData.fold<int>(0, (sum, day) => sum + (day['calls'] as int));
      final todayCalls = weekData.firstWhere(
        (day) => day['isToday'] == true,
        orElse: () => {'calls': 0},
      )['calls'] as int;
      
      return 'Week: $totalCalls calls | Today: $todayCalls calls';
    } catch (e) {
      return 'Unable to load week summary';
    }
  }
  
  /// Quick access to urgent followups count
  Future<int> getUrgentFollowupsCount() async {
    try {
      final stats = await getFollowupStats();
      return (stats['today'] as int) + (stats['overdue'] as int);
    } catch (e) {
      return 0;
    }
  }
  
  /// Check if user has activity today
  Future<bool> hasActivityToday() async {
    try {
      final results = await Future.wait([
        getCallCountForDate(DateTime.now()),
        getTodayFollowups(),
      ]);
      
      return (results[0] as int) > 0 || (results[1] as List).isNotEmpty;
    } catch (e) {
      return false;
    }
  }
}
