import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';

class DataService extends ChangeNotifier {
  final storage = const FlutterSecureStorage();
  final String? apiKey = dotenv.env['API_KEY'];

  // Updated properties based on login response
  String? userId;          // from "user_id": "10338"
  String? userName;        // from "user_name": "demo.ae@fresa.io"
  String? employeeRefId;   // from "employee_ref_id": "11853"
  String? companyRef;      // from "company_ref": "56"
  String? companyName;     // from "companyname": "FRESA DEMO LLC"
  String? branchName;      // from "Branch": "AJMAN"
  String? salesPersonName; // from "Sales_person": "UTHAMAN"
  String? lastUsername;    // For prefilling
  String? lastPassword;    // For prefilling

  // Enhanced getters with better validation
  String get empSalespersonId => employeeRefId ?? '';
  String get userFullName => salesPersonName ?? '';
  
  // Add getter to check if user is logged in
  bool get isLoggedIn => userId != null && 
                         employeeRefId != null && 
                         companyRef != null &&
                         userId!.isNotEmpty &&
                         employeeRefId!.isNotEmpty &&
                         companyRef!.isNotEmpty;

  // Getters for last used credentials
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

  // LOGIN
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
        
        // Store all login response data
        userId = data['user_id']?.toString() ?? '';
        userName = data['user_name']?.toString() ?? '';
        employeeRefId = data['employee_ref_id']?.toString() ?? '';
        companyRef = data['company_ref']?.toString() ?? '';
        companyName = data['companyname']?.toString() ?? '';
        branchName = data['Branch']?.toString() ?? '';
        salesPersonName = data['Sales_person']?.toString() ?? '';

        // Debug login response
        debugPrint('=== LOGIN SUCCESS ===');
        debugPrint('user_id: $userId');
        debugPrint('user_name: $userName');
        debugPrint('employee_ref_id: $employeeRefId');
        debugPrint('company_ref: $companyRef');
        debugPrint('companyname: $companyName');
        debugPrint('Branch: $branchName');
        debugPrint('Sales_person: $salesPersonName');
        debugPrint('===================');

        // Validate that we got valid data
        if (userId!.isEmpty || employeeRefId!.isEmpty || companyRef!.isEmpty) {
          debugPrint('WARNING: Login returned empty session values');
          return {'status': false, 'message': 'Invalid login response - missing session data'};
        }

        // Store session data
        await storage.write(key: 'userId', value: userId);
        await storage.write(key: 'userName', value: userName);
        await storage.write(key: 'employeeRefId', value: employeeRefId);
        await storage.write(key: 'companyRef', value: companyRef);
        await storage.write(key: 'companyName', value: companyName);
        await storage.write(key: 'branchName', value: branchName);
        await storage.write(key: 'salesPersonName', value: salesPersonName);

        // Store last used credentials for prefilling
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

  // SAVE LAST USED CREDENTIALS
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

  // LOAD LAST USED CREDENTIALS
  Future<void> loadLastCredentials() async {
    try {
      lastUsername = await storage.read(key: 'lastUsername');
      lastPassword = await storage.read(key: 'lastPassword');
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading last credentials: $e');
    }
  }

  // LOAD SESSION
  Future<void> loadSession() async {
    try {
      userId = await storage.read(key: 'userId');
      userName = await storage.read(key: 'userName');
      employeeRefId = await storage.read(key: 'employeeRefId');
      companyRef = await storage.read(key: 'companyRef');
      companyName = await storage.read(key: 'companyName');
      branchName = await storage.read(key: 'branchName');
      salesPersonName = await storage.read(key: 'salesPersonName');
      
      // Debug session loading
      debugPrint('=== LOADING SESSION ===');
      debugPrint('user_id: $userId');
      debugPrint('user_name: $userName');
      debugPrint('employee_ref_id: $employeeRefId');
      debugPrint('company_ref: $companyRef');
      debugPrint('companyname: $companyName');
      debugPrint('Branch: $branchName');
      debugPrint('Sales_person: $salesPersonName');
      debugPrint('Session valid: $hasValidSession');
      debugPrint('=======================');
      
      // Also load last credentials when loading session
      await loadLastCredentials();
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading session: $e');
    }
  }

  // CLEAR SESSION
  Future<void> clearSession() async {
    try {
      userId = null;
      userName = null;
      employeeRefId = null;
      companyRef = null;
      companyName = null;
      branchName = null;
      salesPersonName = null;
      // Note: We don't clear lastUsername and lastPassword here
      // so they remain available for prefilling on next login
      await storage.delete(key: 'userId');
      await storage.delete(key: 'userName');
      await storage.delete(key: 'employeeRefId');
      await storage.delete(key: 'companyRef');
      await storage.delete(key: 'companyName');
      await storage.delete(key: 'branchName');
      await storage.delete(key: 'salesPersonName');
      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing session: $e');
    }
  }

  // CLEAR ALL DATA INCLUDING CREDENTIALS (for complete logout)
  Future<void> clearAllData() async {
    try {
      userId = null;
      userName = null;
      employeeRefId = null;
      companyRef = null;
      companyName = null;
      branchName = null;
      salesPersonName = null;
      lastUsername = null;
      lastPassword = null;
      await storage.deleteAll();
      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing all data: $e');
    }
  }

  // ENHANCED COMMON HEADERS WITH BETTER VALIDATION
  Future<Map<String, String>> getHeaders({Map<String, String>? extraHeaders}) async {
    // Ensure session is loaded
    await loadSession();
    
    // Validate session before creating headers
    if (!hasValidSession) {
      debugPrint('WARNING: Creating headers with invalid session data');
      debugPrint('userId: $userId, employeeRefId: $employeeRefId, companyRef: $companyRef');
    }

    final headers = {
      'api_key': apiKey ?? '',
      'user_id': userId ?? '',
      'employee_ref_id': employeeRefId ?? '',
      'company_ref': companyRef ?? '',
      'emp_salesperson_id': employeeRefId ?? '', // Always include this
      'Content-Type': 'application/json',
      if (extraHeaders != null) ...extraHeaders,
    };

    // Debug headers (without sensitive data)
    debugPrint('=== HEADERS DEBUG ===');
    debugPrint('api_key: ${headers['api_key']?.isNotEmpty == true ? '[SET]' : '[EMPTY]'}');
    debugPrint('user_id: ${headers['user_id']}');
    debugPrint('employee_ref_id: ${headers['employee_ref_id']}');
    debugPrint('company_ref: ${headers['company_ref']}');
    debugPrint('emp_salesperson_id: ${headers['emp_salesperson_id']}');
    debugPrint('====================');

    return headers;
  }

  // Legacy method for backward compatibility
  Map<String, String> _getHeaders({Map<String, String>? extraHeaders}) {
    return {
      'api_key': apiKey ?? '',
      'user_id': userId ?? '',
      'employee_ref_id': employeeRefId ?? '',
      'company_ref': companyRef ?? '',
      'emp_salesperson_id': employeeRefId ?? '', // Always include this
      'Content-Type': 'application/json',
      if (extraHeaders != null) ...extraHeaders,
    };
  }

  // DATE FORMAT → DD-MMM-YYYY (Oracle)
  String _formatDate(String date) {
    try {
      final DateTime dt = DateTime.parse(date);
      return DateFormat('dd-MMM-yyyy').format(dt).toUpperCase();
    } catch (e) {
      debugPrint('Date formatting error: $e');
      return date.toUpperCase();
    }
  }

  // Add helper method to convert DD-MMM-YY to ISO date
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
        
        // Convert month abbreviation to number
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        
        // Convert 2-digit year to 4-digit (assuming 20xx for years 00-99)
        final fullYear = year < 100 ? 2000 + year : year;
        
        final convertedDate = DateTime(fullYear, month, day);
        debugPrint('Date conversion: $originalDate -> $convertedDate');
        
        return convertedDate.toIso8601String();
      }
      
      // If not in expected format, try to parse as-is
      return DateTime.parse(originalDate).toIso8601String();
    } catch (e) {
      debugPrint('Error converting date $originalDate: $e');
      return DateTime.now().toIso8601String();
    }
  }

  // ---------- HELPER METHOD TO PARSE ORACLE DATE FORMAT ----------
  DateTime _parseOracleDate(String dateStr) {
    try {
      // Handle DD-MMM-YY format like "28-SEP-24"
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final monthStr = parts[1].toUpperCase();
        final year = int.parse(parts[2]);
        
        // Convert month abbreviation to number
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        
        // Convert 2-digit year to 4-digit (assuming 20xx for years 00-99)
        final fullYear = year < 100 ? 2000 + year : year;
        
        return DateTime(fullYear, month, day);
      }
      
      // If not in expected format, try to parse as-is
      return DateTime.parse(dateStr);
    } catch (e) {
      debugPrint('Error parsing Oracle date format $dateStr: $e');
      return DateTime.now();
    }
  }

  // ---------- HELPER METHOD FOR DATE COMPARISON ----------
  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
           date1.month == date2.month &&
           date1.day == date2.day;
  }

  // Enhanced error handling method
  Map<String, dynamic> _handleHttpError(http.Response response, String operation) {
    try {
      final responseData = jsonDecode(response.body);
      String message = responseData['message']?.toString() ?? 'Operation failed';
      
      // Check for Oracle errors specifically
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
        case 404:
          return {'success': false, 'message': 'Service not found.', 'type': 'not_found'};
        case 422:
          return {'success': false, 'message': message, 'type': 'validation', 'errors': responseData['errors']};
        case 409:
          return {'success': false, 'message': message, 'type': 'duplicate'};
        case 500:
          // Check if it's a specific Oracle error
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

  // ---------- CALL LIST ----------
  Future<List<Map<String, dynamic>>> getCalls({String? fromDate, String? toDate}) async {
    await loadSession();
    final String? url = dotenv.env['CALL_LIST_URL'];
    
    if (url == null) {
      debugPrint('CALL_LIST_URL not found in environment');
      return [];
    }

    if (!hasValidSession) {
      debugPrint('Invalid session for getCalls');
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

  // ---------- GET DAILY CALL DATA FOR CALENDAR ----------
  Future<Map<DateTime, int>> getDailyCallData(DateTime month) async {
    await loadSession();
    
    if (!hasValidSession) {
      debugPrint('Invalid session for getDailyCallData');
      return _generateMockDailyCallData(month);
    }

    try {
      final monthStart = DateTime(month.year, month.month, 1);
      final monthEnd = DateTime(month.year, month.month + 1, 0);
      
      debugPrint('=== DAILY CALL DATA FETCH ===');
      debugPrint('Month: ${month.year}-${month.month}');
      debugPrint('Month start: $monthStart');
      debugPrint('Month end: $monthEnd');
      
      // Use existing getCalls method to get all calls for the month
      final calls = await getCalls(
        fromDate: monthStart.toIso8601String(),
        toDate: monthEnd.toIso8601String(),
      );

      // Process calls to get daily counts
      Map<DateTime, int> dailyCallCounts = {};
      
      for (var call in calls) {
        try {
          // Parse call date - adjust field name based on your API response
          String? callDateStr = call['date']?.toString() ?? 
                               call['call_date']?.toString() ?? 
                               call['Date']?.toString() ??
                               call['Call Date']?.toString();
          
          if (callDateStr != null && callDateStr.isNotEmpty) {
            DateTime callDate;
            
            // Handle different date formats
            if (callDateStr.contains('-') && callDateStr.length <= 11) {
              // Handle DD-MMM-YY format like "28-SEP-24"
              callDate = _parseOracleDate(callDateStr);
            } else {
              // Handle ISO format
              callDate = DateTime.parse(callDateStr);
            }
            
            // Normalize to start of day for grouping
            final normalizedDate = DateTime(callDate.year, callDate.month, callDate.day);
            
            // Only include dates within the requested month
            if (normalizedDate.month == month.month && normalizedDate.year == month.year) {
              dailyCallCounts[normalizedDate] = (dailyCallCounts[normalizedDate] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Error parsing call date for daily data: $e');
        }
      }

      debugPrint('=== DAILY CALL DATA RESULT ===');
      debugPrint('Total calls fetched: ${calls.length}');
      debugPrint('Days with calls: ${dailyCallCounts.length}');
      
      // Log daily call counts
      dailyCallCounts.forEach((date, count) {
        debugPrint('${_formatDate(date.toIso8601String())}: $count calls');
      });
      debugPrint('===============================');

      return dailyCallCounts;
    } catch (e) {
      debugPrint('Error getDailyCallData: $e');
      return _generateMockDailyCallData(month);
    }
  }

  // ---------- GENERATE MOCK DAILY CALL DATA ----------
  Map<DateTime, int> _generateMockDailyCallData(DateTime month) {
    final Map<DateTime, int> data = {};
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 0);
    final now = DateTime.now();
    
    debugPrint('=== GENERATING MOCK DAILY DATA ===');
    debugPrint('Month: ${month.year}-${month.month}');
    debugPrint('Days in month: ${monthEnd.day}');
    
    for (int day = 1; day <= monthEnd.day; day++) {
      final date = DateTime(month.year, month.month, day);
      
      // Only add data for past days and today (not future days)
      if (date.isBefore(now) || _isSameDay(date, now)) {
        int callCount = 0;
        
        // Generate realistic patterns
        final dayOfWeek = date.weekday; // 1=Monday, 7=Sunday
        
        if (dayOfWeek >= 1 && dayOfWeek <= 5) {
          // Weekdays: More calls
          callCount = 5 + (day % 10) + ((date.hashCode % 8).abs());
        } else {
          // Weekends: Fewer calls
          callCount = (day % 4) + ((date.hashCode % 3).abs());
        }
        
        // Ensure some variation and realistic ranges
        callCount = callCount.clamp(0, 20);
        
        if (callCount > 0) {
          final normalizedDate = DateTime(date.year, date.month, date.day);
          data[normalizedDate] = callCount;
          debugPrint('Mock data - Day ${day}: $callCount calls');
        }
      }
    }
    
    debugPrint('Generated ${data.length} days with call data');
    debugPrint('=================================');
    
    return data;
  }

  // ---------- WEEKLY CALL DATA METHOD ----------
  Future<List<Map<String, dynamic>>> getWeeklyCallData(DateTime weekStart) async {
    try {
      await loadSession();
      
      if (!hasValidSession) {
        debugPrint('Invalid session for getWeeklyCallData');
        return _generateMockWeeklyData(weekStart);
      }

      // Calculate week end
      final weekEnd = weekStart.add(const Duration(days: 6));
      
      debugPrint('=== WEEKLY CALL DATA FETCH ===');
      debugPrint('Week start: $weekStart');
      debugPrint('Week end: $weekEnd');
      
      // Use existing getCalls method with date range
      final calls = await getCalls(
        fromDate: weekStart.toIso8601String(),
        toDate: weekEnd.toIso8601String(),
      );

      // Process calls to get daily counts
      Map<int, int> dailyCounts = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0}; // Mon-Sun
      
      for (var call in calls) {
        try {
          // Parse call date - adjust field name based on your API response
          String? callDateStr = call['date']?.toString() ?? 
                               call['call_date']?.toString() ?? 
                               call['Date']?.toString() ??
                               call['Call Date']?.toString();
          
          if (callDateStr != null && callDateStr.isNotEmpty) {
            DateTime callDate;
            
            // Handle different date formats
            if (callDateStr.contains('-') && callDateStr.length <= 11) {
              // Handle DD-MMM-YY format like "28-SEP-24"
              callDate = _parseOracleDate(callDateStr);
            } else {
              // Handle ISO format
              callDate = DateTime.parse(callDateStr);
            }
            
            int weekday = callDate.weekday - 1; // Convert to 0-6 (Mon-Sun)
            if (weekday >= 0 && weekday <= 6) {
              dailyCounts[weekday] = (dailyCounts[weekday] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Error parsing call date: $e');
        }
      }

      // Transform to weekly data format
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

      debugPrint('=== WEEKLY CALL DATA RESULT ===');
      debugPrint('Total calls fetched: ${calls.length}');
      for (var day in weeklyData) {
        final dayName = day['day'] as String;
        final callCount = day['calls'] as int;
        final isToday = day['isToday'] as bool;
        debugPrint('$dayName: $callCount calls${isToday ? ' (TODAY)' : ''}');
      }
      debugPrint('===============================');

      return weeklyData;
    } catch (e) {
      debugPrint('Error getWeeklyCallData: $e');
      return _generateMockWeeklyData(weekStart);
    }
  }

  // ---------- MONTHLY CALL SUMMARY METHOD ----------
  Future<List<Map<String, dynamic>>> getMonthlyCallSummary(DateTime month) async {
    try {
      await loadSession();
      
      if (!hasValidSession) {
        debugPrint('Invalid session for getMonthlyCallSummary');
        return _generateMockMonthlyData(month);
      }

      final monthStart = DateTime(month.year, month.month, 1);
      final monthEnd = DateTime(month.year, month.month + 1, 0);
      final weeksInMonth = ((monthEnd.day + monthStart.weekday - 1) / 7).ceil();
      
      debugPrint('=== MONTHLY CALL SUMMARY FETCH ===');
      debugPrint('Month: ${month.year}-${month.month}');
      debugPrint('Month start: $monthStart');
      debugPrint('Month end: $monthEnd');
      debugPrint('Weeks in month: $weeksInMonth');
      
      // Get all calls for the month
      final calls = await getCalls(
        fromDate: monthStart.toIso8601String(),
        toDate: monthEnd.toIso8601String(),
      );

      // Generate weekly summaries
      final monthlySummary = List.generate(weeksInMonth, (weekIndex) {
        final weekStart = monthStart.add(Duration(days: weekIndex * 7 - monthStart.weekday + 1));
        final weekEnd = weekStart.add(Duration(days: 6));
        
        // Check if this is the current week
        final now = DateTime.now();
        final currentWeekStart = now.subtract(Duration(days: now.weekday - 1));
        final isCurrentWeek = weekStart.year == currentWeekStart.year &&
                             weekStart.month == currentWeekStart.month &&
                             weekStart.day == currentWeekStart.day;
        
        // Count calls for this week
        int weekCallCount = 0;
        for (var call in calls) {
          try {
            String? callDateStr = call['date']?.toString() ?? 
                                 call['call_date']?.toString() ?? 
                                 call['Date']?.toString() ??
                                 call['Call Date']?.toString();
            
            if (callDateStr != null && callDateStr.isNotEmpty) {
              DateTime callDate;
              
              if (callDateStr.contains('-') && callDateStr.length <= 11) {
                callDate = _parseOracleDate(callDateStr);
              } else {
                callDate = DateTime.parse(callDateStr);
              }
              
              // Check if call falls within this week
              if (callDate.isAfter(weekStart.subtract(Duration(days: 1))) &&
                  callDate.isBefore(weekEnd.add(Duration(days: 1)))) {
                weekCallCount++;
              }
            }
          } catch (e) {
            debugPrint('Error parsing call date for monthly summary: $e');
          }
        }
        
        return {
          'weekStart': weekStart.toIso8601String(),
          'weekEnd': weekEnd.toIso8601String(),
          'weekLabel': 'Week ${weekIndex + 1}',
          'calls': weekCallCount,
          'isCurrentWeek': isCurrentWeek,
        };
      });

      debugPrint('=== MONTHLY CALL SUMMARY RESULT ===');
      debugPrint('Total calls fetched: ${calls.length}');
      for (var week in monthlySummary) {
        final weekLabel = week['weekLabel'] as String;
        final callCount = week['calls'] as int;
        final isCurrentWeek = week['isCurrentWeek'] as bool;
        debugPrint('$weekLabel: $callCount calls${isCurrentWeek ? ' (CURRENT)' : ''}');
      }
      debugPrint('==================================');

      return monthlySummary;
    } catch (e) {
      debugPrint('Error getMonthlyCallSummary: $e');
      return _generateMockMonthlyData(month);
    }
  }

  // ---------- GET CALL DATA FOR DASHBOARD ----------
  Future<List<Map<String, dynamic>>> getCallData() async {
    await loadSession();
    
    if (!hasValidSession) {
      debugPrint('Invalid session for getCallData');
      return _generateMockCallData();
    }

    try {
      // Get calls for the current week
      final now = DateTime.now();
      final weekStart = now.subtract(Duration(days: now.weekday - 1));
      
      return await getWeeklyCallData(weekStart);
    } catch (e) {
      debugPrint('Error getCallData: $e');
      return _generateMockCallData();
    }
  }

  // ---------- FIX THE EXISTING getMonthlyCallData METHOD ----------
  Future<List<Map<String, dynamic>>> getMonthlyCallData() async {
    try {
      final monthlyData = await getMonthlyCallSummary(DateTime.now());
      
      // Fix the type casting issue in the where clause
      return monthlyData.where((week) {
        // Safely handle type conversion for calls
        final callsValue = week['calls'];
        int calls = 0;
        if (callsValue is int) {
          calls = callsValue;
        } else if (callsValue is String) {
          calls = int.tryParse(callsValue) ?? 0;
        }
        
        // Safely handle type conversion for isCurrentWeek
        final currentWeekValue = week['isCurrentWeek'];
        bool isCurrentWeek = false;
        if (currentWeekValue is bool) {
          isCurrentWeek = currentWeekValue;
        }
        
        return calls > 0 || isCurrentWeek;
      }).toList();
      
    } catch (e) {
      debugPrint('Error fetching monthly call data: $e');
      return [];
    }
  }

  // ---------- MOCK DATA GENERATORS ----------
  List<Map<String, dynamic>> _generateMockWeeklyData(DateTime weekStart) {
    final now = DateTime.now();
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final isToday = date.day == now.day && 
                      date.month == now.month && 
                      date.year == now.year;
      final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
      
      // Mock call counts - higher on weekdays, lower on weekends
      int callCount = 0;
      if (date.isBefore(now) || isToday) {
        if (index < 5) { // Monday to Friday
          callCount = isToday ? 12 : (8 + (index * 2) + (date.day % 5));
        } else { // Weekend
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

  List<Map<String, dynamic>> _generateMockMonthlyData(DateTime month) {
    final monthStart = DateTime(month.year, month.month, 1);
    final monthEnd = DateTime(month.year, month.month + 1, 0);
    final weeksInMonth = ((monthEnd.day + monthStart.weekday - 1) / 7).ceil();
    final now = DateTime.now();
    
    return List.generate(weeksInMonth, (weekIndex) {
      final weekStart = monthStart.add(Duration(days: weekIndex * 7 - monthStart.weekday + 1));
      final weekEnd = weekStart.add(Duration(days: 6));
      
      // Check if this is the current week
      final currentWeekStart = now.subtract(Duration(days: now.weekday - 1));
      final isCurrentWeek = weekStart.year == currentWeekStart.year &&
                           weekStart.month == currentWeekStart.month &&
                           weekStart.day == currentWeekStart.day;
      
      // Mock weekly call totals - vary based on week
      final totalCalls = 35 + (weekIndex * 8) + ((month.month + weekIndex) % 25);
      
      return {
        'weekStart': weekStart.toIso8601String(),
        'weekEnd': weekEnd.toIso8601String(),
        'weekLabel': 'Week ${weekIndex + 1}',
        'calls': totalCalls,
        'isCurrentWeek': isCurrentWeek,
      };
    });
  }

  // Generate mock call data for demonstration or fallback
  List<Map<String, dynamic>> _generateMockCallData() {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final isToday = date.day == now.day && date.month == now.month && date.year == now.year;
      final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
      
      // Generate realistic call counts (higher on weekdays, lower on weekends)
      int callCount;
      if (index < 5) { // Monday to Friday
        callCount = isToday ? 12 : (8 + (index * 2) + (now.millisecond % 5));
      } else { // Weekend
        callCount = isToday ? 3 : (2 + (now.millisecond % 3));
      }
      
      return {
        'date': date,
        'day': dayOfWeek,
        'calls': callCount,
        'isToday': isToday,
      };
    });
  }

  // ---------- CLIENT LIST ----------
  Future<List<Map<String, dynamic>>> getClients() async {
    await loadSession();
    final String? url = dotenv.env['CLIENT_LIST_URL'];
    
    if (url == null) {
      debugPrint('CLIENT_LIST_URL not found in environment');
      return [];
    }

    if (!hasValidSession) {
      debugPrint('Invalid session for getClients');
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

  // ---------- FOLLOW-UP LIST ----------
  Future<List<Map<String, dynamic>>> getFollowups({
    String? fromDate,
    String? toDate,
  }) async {
    await loadSession();
    final String? url = dotenv.env['FOLLOWUP_LIST_URL'];
    
    if (url == null) {
      debugPrint('FOLLOWUP_LIST_URL not found in environment');
      return [];
    }

    if (!hasValidSession) {
      debugPrint('Invalid session for getFollowups');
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
        debugPrint('getFollowups failed: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      debugPrint('Error getFollowups: $e');
    }
    return [];
  }

  // ---------- OUTSTANDING ----------
  Future<List<Map<String, dynamic>>> getOutstandings({String? customerRef}) async {
    await loadSession();
    final String? url = dotenv.env['OUTSTANDING_LIST_URL'];
    
    if (url == null) {
      debugPrint('OUTSTANDING_LIST_URL not found in environment');
      return [];
    }

    if (!hasValidSession) {
      debugPrint('Invalid session for getOutstandings');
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

  // ---------- CALL ENTRY ----------
  Future<bool> addCall(Map<String, dynamic> payload) async {
    await loadSession();
    final String? url = dotenv.env['CALL_ENTRY_URL'];
    
    if (url == null) {
      debugPrint('CALL_ENTRY_URL not found in environment');
      return false;
    }

    if (!hasValidSession) {
      debugPrint('Invalid session for addCall');
      return false;
    }

    try {
      final headers = await getHeaders();

      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        debugPrint('addCall failed: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Error addCall: $e');
      return false;
    }
  }

  // ---------- CLIENT CREATE ---------- 
  Future<Map<String, dynamic>> createClient(Map<String, dynamic> payload) async {
    await loadSession();
    final String? url = dotenv.env['CLIENT_CREATE_URL'];

    if (url == null) {
      return {'success': false, 'message': 'CLIENT_CREATE_URL not found in environment', 'type': 'config_error'};
    }

    if (!hasValidSession) {
      debugPrint('=== SESSION VALIDATION FAILED ===');
      debugPrint('userId: $userId');
      debugPrint('employeeRefId: $employeeRefId');
      debugPrint('companyRef: $companyRef');
      debugPrint('================================');
      return {'success': false, 'message': 'Invalid session. Please login again.', 'type': 'session_error'};
    }

    try {
      // Clean payload - remove empty values but keep meaningful zeros
      payload.removeWhere((key, value) => 
        value == null || 
        (value is String && value.trim().isEmpty)
      );

      debugPrint('=== CLIENT CREATE DEBUG ===');
      debugPrint('URL: $url');
      debugPrint('Payload: ${jsonEncode(payload)}');

      final headers = await getHeaders();

      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body: ${response.body}');
      debugPrint('');

      if (response.body.isEmpty) {
        return {'success': false, 'message': 'Empty response from server', 'type': 'empty_response'};
      }

      // Handle Oracle error responses first (before trying to parse JSON)
      if (response.body.contains('ORA-01400') || response.body.contains('cannot insert NULL')) {
        debugPrint('Oracle constraint violation detected');
        return {'success': false, 'message': 'Session expired or invalid employee data. Please logout and login again.', 'type': 'session_error'};
      }

      try {
        final responseData = jsonDecode(response.body);
        
        if (response.statusCode == 200 || response.statusCode == 201) {
          // Check the message content to determine if it's actually a success or error
          if (responseData is Map<String, dynamic>) {
            String message = responseData['message']?.toString() ?? '';
            
            // Check for actual success indicators
            if (message.toLowerCase().contains('created successfully') ||
                message.toLowerCase().contains('client created') ||
                message.toLowerCase().contains('success')) {
              return {'success': true, 'message': message, 'data': responseData};
            } 
            // Check for duplicate/already exists indicators
            else if (message.toLowerCase().contains('already available') ||
                    message.toLowerCase().contains('already exists') ||
                    message.toLowerCase().contains('already present') ||
                    message.toLowerCase().contains('duplicate') ||
                    message.toLowerCase().contains('exists') ||
                    message.toLowerCase().contains('client already') ||
                    message.toLowerCase().contains('name already') ||
                    message.toLowerCase().contains('record exists') ||
                    message.toLowerCase().contains('entry exists')) {
              return {'success': false, 'message': message, 'type': 'duplicate'};
            }
            // Any other message - treat as error due to ambiguity
            else {
              return {
                'success': false, 
                'message': message.isNotEmpty ? message : 'Unknown response from server',
                'type': 'unknown',
                'data': responseData
              };
            }
          }
          // If no message in response but success status, assume success
          return {'success': true, 'message': 'Client created successfully'};
        } else {
          // Handle non-success status codes
          return _handleHttpError(response, 'Create client');
        }
      } catch (jsonError) {
        debugPrint('JSON parsing error in createClient: $jsonError');
        
        // If JSON parsing fails but we have Oracle error in response body
        if (response.body.contains('ORA-') || response.body.contains('ERROR')) {
          return {'success': false, 'message': 'Database error: Please logout and login again to refresh your session.', 'type': 'database_error'};
        }
        
        return {'success': false, 'message': 'Invalid server response format.', 'type': 'format_error'};
      }
    } on http.ClientException catch (e) {
      debugPrint('Network error in createClient: $e');
      return {'success': false, 'message': 'Network connection error. Please check your internet connection.', 'type': 'network'};
    } catch (e) {
      debugPrint('Error createClient: $e');
      
      // Enhanced error categorization
      String errorMsg = e.toString().toLowerCase();
      if (errorMsg.contains('timeout')) {
        return {'success': false, 'message': 'Request timeout. Please check your connection and try again.', 'type': 'timeout'};
      } else if (errorMsg.contains('socket') || errorMsg.contains('connection')) {
        return {'success': false, 'message': 'Network connection error. Please check your internet connection.', 'type': 'network'};
      } else {
        return {'success': false, 'message': 'An unexpected error occurred. Please try again.', 'type': 'unknown_error'};
      }
    }
  }

  // ---------- CHECK CLIENT EXISTS ----------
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

  // ---------- VALIDATE SESSION ----------
  Future<bool> validateSession() async {
    await loadSession();
    return hasValidSession;
  }

  // ========== FOLLOW-UP DASHBOARD METHODS ==========

  // ---------- GET FOLLOW-UP DATA FOR DASHBOARD ----------
  Future<List<Map<String, dynamic>>> getFollowupData() async {
    await loadSession();
    
    if (!hasValidSession) {
      debugPrint('Invalid session for getFollowupData');
      return [];
    }

    try {
      // Get follow-ups for current month and surrounding months
      final now = DateTime.now();
      final currentMonth = DateTime(now.year, now.month, 1);
      final threeMonthsAgo = DateTime(currentMonth.year, currentMonth.month - 3, 1);
      final threeMonthsAhead = DateTime(currentMonth.year, currentMonth.month + 4, 0);
      
      debugPrint('=== FOLLOW-UP DATA FETCH ===');
      debugPrint('Current date: $now');
      debugPrint('Fetching from: $threeMonthsAgo');
      debugPrint('Fetching to: $threeMonthsAhead');
      
      final followups = await getFollowups(
        fromDate: threeMonthsAgo.toIso8601String(),
        toDate: threeMonthsAhead.toIso8601String(),
      );

      // Transform the data to match the dashboard calendar format based on your API response
      final transformedFollowups = followups.map((followup) {
        // Parse the followup date from DD-MMM-YY format
        String originalDate = followup['followup date']?.toString() ?? '';
        
        debugPrint('=== INDIVIDUAL FOLLOWUP DEBUG ===');
        debugPrint('Original API followup record: $followup');
        debugPrint('Original date field: $originalDate');
        
        // Convert DD-MMM-YY to proper ISO date
        String convertedDate = _convertFollowupDate(originalDate);
        
        final transformed = {
          'id': followup['id']?.toString() ?? '',
          'clientName': followup['Client']?.toString() ?? 'Unknown Client',
          'date': convertedDate,
          'time': '00:00', // No time field in your API
          'status': 'pending', // Default status since not in your API
          'remarks': followup['description']?.toString() ?? '',
          'type': 'follow-up',
          'priority': followup['Priority']?.toString() ?? 'medium',
          'activity': followup['followup activity']?.toString() ?? '',
          'action': followup['followup Action']?.toString() ?? '',
          'backgroundColor': followup['background_color']?.toString() ?? '#4CAF50',
          'createdOn': followup['created on']?.toString() ?? '',
        };
        
        debugPrint('Transformed followup: $transformed');
        debugPrint('================================');
        
        return transformed;
      }).toList();

      debugPrint('=== FOLLOW-UP DATA FOR DASHBOARD ===');
      debugPrint('Total follow-ups fetched: ${transformedFollowups.length}');
      debugPrint('Date range: ${_formatDate(threeMonthsAgo.toIso8601String())} to ${_formatDate(threeMonthsAhead.toIso8601String())}');
      
      // Log each follow-up with its converted date
      for (var followup in transformedFollowups) {
        debugPrint('Followup: ${followup['clientName']} - Converted date: ${followup['date']}');
      }
      debugPrint('===================================');

      return transformedFollowups;
    } catch (e) {
      debugPrint('Error getFollowupData: $e');
      return [];
    }
  }

  // ---------- GET TODAY'S FOLLOW-UPS ----------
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

      // Sort by time
      todayFollowups.sort((a, b) {
        final timeA = a['time']?.toString() ?? '00:00';
        final timeB = b['time']?.toString() ?? '00:00';
        return timeA.compareTo(timeB);
      });

      debugPrint('Today\'s follow-ups count: ${todayFollowups.length}');
      return todayFollowups;
    } catch (e) {
      debugPrint('Error getTodayFollowups: $e');
      return [];
    }
  }

  // ---------- GET OVERDUE FOLLOW-UPS ----------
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

      // Sort by date (oldest first)
      overdueFollowups.sort((a, b) {
        try {
          final dateA = DateTime.parse(a['date']?.toString() ?? '');
          final dateB = DateTime.parse(b['date']?.toString() ?? '');
          return dateA.compareTo(dateB);
        } catch (e) {
          return 0;
        }
      });

      debugPrint('Overdue follow-ups count: ${overdueFollowups.length}');
      return overdueFollowups;
    } catch (e) {
      debugPrint('Error getOverdueFollowups: $e');
      return [];
    }
  }

  // ---------- GET UPCOMING FOLLOW-UPS ----------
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

      // Sort by date (nearest first)
      upcomingFollowups.sort((a, b) {
        try {
          final dateA = DateTime.parse(a['date']?.toString() ?? '');
          final dateB = DateTime.parse(b['date']?.toString() ?? '');
          return dateA.compareTo(dateB);
        } catch (e) {
          return 0;
        }
      });

      debugPrint('Upcoming follow-ups count (next $days days): ${upcomingFollowups.length}');
      return upcomingFollowups;
    } catch (e) {
      debugPrint('Error getUpcomingFollowups: $e');
      return [];
    }
  }

  // ---------- GET FOLLOW-UP STATS FOR DASHBOARD ----------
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
        'todayItems': results[0].take(3).toList(), // First 3 for preview
        'overdueItems': results[1].take(3).toList(), // First 3 for preview
        'upcomingItems': results[2].take(3).toList(), // First 3 for preview
      };

      debugPrint('=== FOLLOW-UP STATS ===');
      debugPrint('Today: ${stats['today']}');
      debugPrint('Overdue: ${stats['overdue']}');
      debugPrint('Upcoming: ${stats['upcoming']}');
      debugPrint('Total: ${stats['total']}');
      debugPrint('=====================');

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

  // ---------- REFRESH FOLLOW-UP DATA ----------
  Future<void> refreshFollowupData() async {
    try {
      await getFollowupData();
      notifyListeners();
      debugPrint('Follow-up data refreshed and listeners notified');
    } catch (e) {
      debugPrint('Error refreshing follow-up data: $e');
    }
  }

  // ---------- GET CALL ANALYTICS FOR DASHBOARD ----------
  Future<Map<String, dynamic>> getCallAnalytics() async {
    try {
      final callData = await getCallData();
      
      int totalCalls = 0;
      int todayCalls = 0;
      
      for (var day in callData) {
        final calls = day['calls'] as int? ?? 0;
        totalCalls += calls;
        // Fixed type casting issue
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

      debugPrint('=== CALL ANALYTICS ===');
      debugPrint('Total Weekly: $totalCalls');
      debugPrint('Today: $todayCalls');
      debugPrint('Average: ${averageCalls.toStringAsFixed(1)}');
      debugPrint('Best Day: ${analytics['bestDay']}');
      debugPrint('Performance: ${analytics['performance']}');
      debugPrint('=====================');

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

  // Helper method to find the best call day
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
      debugPrint('Error finding best call day: $e');
      return 'N/A';
    }
  }

  // Helper method to get call performance indicator
  String _getCallPerformance(int todayCalls, double averageCalls) {
    if (averageCalls == 0) return 'Unknown';
    
    try {
      double ratio = todayCalls / averageCalls;
      
      if (ratio >= 1.2) return 'Excellent';
      if (ratio >= 1.0) return 'Good';
      if (ratio >= 0.8) return 'Average';
      return 'Below Average';
    } catch (e) {
      debugPrint('Error calculating performance: $e');
      return 'Unknown';
    }
  }

  // ---------- REFRESH CALL DATA ----------
  Future<void> refreshCallData() async {
    try {
      await getCallData();
      notifyListeners();
      debugPrint('Call data refreshed and listeners notified');
    } catch (e) {
      debugPrint('Error refreshing call data: $e');
    }
  }

  // ---------- GET DASHBOARD SUMMARY ----------
  Future<Map<String, dynamic>> getDashboardSummary() async {
    try {
      final results = await Future.wait([
        getFollowupStats(),
        getCallAnalytics(),
      ]);

      final followupStats = results[0] as Map<String, dynamic>;
      final callAnalytics = results[1] as Map<String, dynamic>;

      // Extract values safely to avoid type casting issues
      final overdueCount = followupStats['overdue'] as int? ?? 0;
      final todayCount = followupStats['today'] as int? ?? 0;
      final totalCount = followupStats['total'] as int? ?? 0;
      final performance = callAnalytics['performance'] as String? ?? 'Unknown';
      final todayCallsCount = callAnalytics['todayCalls'] as int? ?? 0;
      final weeklyCallsCount = callAnalytics['totalWeekly'] as int? ?? 0;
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

      debugPrint('=== DASHBOARD SUMMARY ===');
      debugPrint('Follow-ups - Today: $todayCount, Overdue: $overdueCount');
      debugPrint('Calls - Today: $todayCallsCount, Weekly: $weeklyCallsCount');
      debugPrint('Has Urgent: $hasUrgent');
      debugPrint('Performance: $performance');
      debugPrint('========================');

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

  // ---------- REFRESH ALL DASHBOARD DATA ----------
  Future<void> refreshDashboard() async {
    try {
      await Future.wait([
        refreshFollowupData(),
        refreshCallData(),
      ]);
      debugPrint('Dashboard data refreshed successfully');
      notifyListeners();
    } catch (e) {
      debugPrint('Error refreshing dashboard data: $e');
    }
  }

  // ========== ADDITIONAL HELPER METHODS ==========

  // ---------- GET WEEKLY CALL SUMMARY ----------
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
      
      final summary = {
        'daily': dailySummary,
        'total': totalCalls,
        'average': totalCalls / 7,
        'max': maxCalls,
        'bestDay': bestDay,
        'weekData': callData,
      };
      
      return summary;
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

  // ---------- GET FOLLOWUP PRIORITY BREAKDOWN ----------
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
      
      debugPrint('=== PRIORITY BREAKDOWN ===');
      priorityCount.forEach((priority, count) {
        debugPrint('$priority: $count');
      });
      debugPrint('=========================');
      
      return priorityCount;
    } catch (e) {
      debugPrint('Error getFollowupPriorityBreakdown: $e');
      return {'high': 0, 'medium': 0, 'low': 0, 'unknown': 0};
    }
  }

  // ---------- GET ACTIVITY TYPE BREAKDOWN ----------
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
      
      debugPrint('=== ACTIVITY BREAKDOWN ===');
      activityCount.forEach((activity, count) {
        debugPrint('$activity: $count');
      });
      debugPrint('=========================');
      
      return activityCount;
    } catch (e) {
      debugPrint('Error getActivityTypeBreakdown: $e');
      return <String, int>{};
    }
  }

  // ---------- FORMAT DATE FOR DISPLAY ----------
  String formatDateForDisplay(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'N/A';
    
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      debugPrint('Error formatting date for display: $e');
      return dateString;
    }
  }

  // ---------- FORMAT TIME FOR DISPLAY ----------
  String formatTimeForDisplay(String? timeString) {
    if (timeString == null || timeString.isEmpty) return 'N/A';
    
    try {
      // Assuming timeString is in HH:mm format
      final parts = timeString.split(':');
      if (parts.length >= 2) {
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        
        // Format to 12-hour format
        final period = hour >= 12 ? 'PM' : 'AM';
        final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
        return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
      }
      return timeString;
    } catch (e) {
      debugPrint('Error formatting time for display: $e');
      return timeString;
    }
  }

  // ---------- GET DAYS UNTIL DATE ----------
  int getDaysUntilDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 0;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDay = DateTime(date.year, date.month, date.day);
      
      return targetDay.difference(today).inDays;
    } catch (e) {
      debugPrint('Error calculating days until date: $e');
      return 0;
    }
  }

  // ---------- IS DATE TODAY ----------
  bool isDateToday(String? dateString) {
    if (dateString == null || dateString.isEmpty) return false;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      return date.year == now.year && 
             date.month == now.month && 
             date.day == now.day;
    } catch (e) {
      debugPrint('Error checking if date is today: $e');
      return false;
    }
  }

  // ---------- IS DATE OVERDUE ----------
  bool isDateOverdue(String? dateString) {
    if (dateString == null || dateString.isEmpty) return false;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDay = DateTime(date.year, date.month, date.day);
      
      return targetDay.isBefore(today);
    } catch (e) {
      debugPrint('Error checking if date is overdue: $e');
      return false;
    }
  }

  // ---------- GET URGENCY LEVEL ----------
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
      debugPrint('Error getting urgency level: $e');
      return 'unknown';
    }
  }

  // ---------- GET PERFORMANCE INSIGHTS ----------
  Map<String, dynamic> getPerformanceInsights() {
    try {
      return {
        'salesPersonName': salesPersonName ?? 'Unknown',
        'companyName': companyName ?? 'Unknown',
        'branchName': branchName ?? 'Unknown',
        'sessionActive': hasValidSession,
        'lastActivity': DateTime.now().toIso8601String(),
        'appVersion': '1.0.0',
      };
    } catch (e) {
      debugPrint('Error getting performance insights: $e');
      return {
        'salesPersonName': 'Unknown',
        'companyName': 'Unknown',
        'branchName': 'Unknown',
        'sessionActive': false,
        'lastActivity': DateTime.now().toIso8601String(),
        'appVersion': '1.0.0',
      };
    }
  }

  // ---------- CLEAR CACHE ----------
  void clearCache() {
    // Clear any cached data if needed
    notifyListeners();
    debugPrint('Cache cleared and listeners notified');
  }

  // ---------- GET APP VERSION INFO ----------
  Map<String, String> getAppInfo() {
    return {
      'version': '1.0.0',
      'build': '1',
      'environment': 'production',
      'lastUpdated': DateTime.now().toIso8601String(),
      'platform': 'Flutter Web/Mobile',
    };
  }

  // ---------- NETWORK STATUS CHECK ----------
  Future<bool> checkNetworkConnectivity() async {
    try {
      // Simple connectivity check using a lightweight API call
      final response = await http.get(
        Uri.parse('https://httpbin.org/status/200'),
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Network connectivity check failed: $e');
      return false;
    }
  }

  // ---------- SYNC STATUS ----------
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

  // ---------- DISPOSE RESOURCES ----------
  @override
  void dispose() {
    // Clean up any resources if needed
    debugPrint('DataService disposed');
    super.dispose();
  }
}
