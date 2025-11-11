import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../services/data_service.dart';
import 'call_list_page.dart';

// Color Constants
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
  
  // Reminder text colors based on urgency
  static const Color overdueText = Color(0xFFB71C1C); // Dark red for overdue
  static const Color todayText = Color(0xFFE65100); // Dark orange for today
  static const Color upcomingText = Color(0xFF1976D2); // Dark blue for upcoming
  static const Color normalText = Color(0xFF2E7D32); // Dark green for normal
  
  static const Color drawerBackground = Color(0xFFE8F4FD);
  static const Color dialogBackground = Color(0xFFE8F4FD);
}

class CallDataPoint {
  final DateTime date;
  final int calls;
  final String label;
  final bool isToday;

  const CallDataPoint({
    required this.date,
    required this.calls,
    required this.label,
    required this.isToday,
  });

  factory CallDataPoint.fromMap(Map<String, dynamic> map) {
    final validatedMap = _validateApiResponse(map);
    final parsedDate = _parseDateTime(validatedMap['date']?.toString()) ?? DateTime.now();
    
    final normalizedDate = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    
    return CallDataPoint(
      date: normalizedDate,
      calls: validatedMap['calls'] as int? ?? 0,
      label: validatedMap['day']?.toString() ?? _getDayLabel(normalizedDate),
      isToday: normalizedDate.isAtSameMomentAs(normalizedToday),
    );
  }

  static Map<String, dynamic> _validateApiResponse(Map<String, dynamic> response) {
    final validated = <String, dynamic>{};
    validated['date'] = response['date']?.toString() ?? '';
    validated['calls'] = (response['calls'] is int) ? response['calls'] : 0;
    validated['day'] = response['day']?.toString() ?? '';
    validated['isToday'] = response['isToday'] is bool ? response['isToday'] : false;
    return validated;
  }

  static DateTime? _parseDateTime(String? dateValue) {
    if (dateValue == null || dateValue.isEmpty) return DateTime.now();
    try {
      final parsed = DateTime.parse(dateValue);
      return DateTime(parsed.year, parsed.month, parsed.day);
    } catch (e) {
      debugPrint('Error parsing date: $dateValue - $e');
      return DateTime.now();
    }
  }

  static String _getDayLabel(DateTime date) {
    const dayLabels = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return dayLabels[date.weekday % 7];
  }
}

class CallItem {
  final String refId;
  final String clientName;
  final String contactName;
  final String contactNo;
  final DateTime? callDate;
  final String callActivity;
  final String remarks;

  const CallItem({
    required this.refId,
    required this.clientName,
    required this.contactName,
    required this.contactNo,
    this.callDate,
    required this.callActivity,
    required this.remarks,
  });

  factory CallItem.fromMap(Map<String, dynamic> map) {
    return CallItem(
      refId: map['ref_id']?.toString() ?? '',
      clientName: map['client_name']?.toString() ?? 
                 map['Client']?.toString() ?? 
                 map['clientName']?.toString() ?? 'Unknown Client',
      contactName: map['contact_name']?.toString() ?? '',
      contactNo: map['contact_no']?.toString() ?? '',
      callDate: _parseDate(map['call_date'] ?? map['date'] ?? map['Date']),
      callActivity: map['call_activity']?.toString() ?? '',
      remarks: map['remarks']?.toString() ?? '',
    );
  }

  static DateTime? _parseDate(dynamic dateValue) {
    if (dateValue == null || dateValue.toString().isEmpty) return null;
    try {
      return DateTime.parse(dateValue.toString());
    } catch (e) {
      debugPrint('Error parsing call date: $dateValue - $e');
      return null;
    }
  }
}

/// Enhanced FollowupItem class matching the followup list page structure
class FollowupItem {
  final String id;
  final String clientName;
  final DateTime date;
  final String activity;
  final String priority;
  final String status;
  final String description;
  final String action;
  final String createdOn;
  final String originalDate;

  const FollowupItem({
    required this.id,
    required this.clientName,
    required this.date,
    required this.activity,
    required this.priority,
    required this.status,
    this.description = '',
    this.action = '',
    this.createdOn = '',
    this.originalDate = '',
  });

  // Enhanced logic matching followup list page exactly
  bool get isOverdue {
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    return dateOnly.isBefore(todayOnly) && !isCompleted;
  }

  bool get isToday {
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    return dateOnly.isAtSameMomentAs(todayOnly) && !isCompleted;
  }

  bool get isUpcoming {
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    final weekFromNow = todayOnly.add(const Duration(days: 7));
    return dateOnly.isAfter(todayOnly) && 
           dateOnly.isBefore(weekFromNow) && 
           !isCompleted;
  }

  bool get isCompleted {
    final statusLower = status.toLowerCase();
    return statusLower == 'completed' || 
           statusLower == 'done' || 
           statusLower == 'closed';
  }

  bool get isHighPriority {
    return priority.toLowerCase() == 'high';
  }

  int get daysPastDue {
    if (!isOverdue) return 0;
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    return todayOnly.difference(dateOnly).inDays;
  }

  int get daysUntilDue {
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    return dateOnly.difference(todayOnly).inDays;
  }

  // Priority level for sorting (same as followup list)
  int get priorityLevel {
    switch (priority.toLowerCase()) {
      case 'high':
        return 3;
      case 'medium':
        return 2;
      case 'low':
        return 1;
      default:
        return 2; // Default to medium
    }
  }

  factory FollowupItem.fromMap(Map<String, dynamic> map) {
    final followupDate = map['followup date']?.toString() ?? 
                       map['Followup_Date']?.toString() ?? 
                       map['followup_date']?.toString() ?? '';

    final clientName = map['Client']?.toString() ?? 
                      map['Client_Name']?.toString() ?? 
                      map['client_name']?.toString() ?? 
                      map['clientName']?.toString() ?? 
                      'Unknown';

    final activity = map['followup activity']?.toString() ?? 
                    map['Followup_Activity']?.toString() ?? 
                    map['followup_activity']?.toString() ?? 
                    map['activity']?.toString() ?? 
                    'No activity';

    final priority = map['Priority']?.toString() ?? 
                    map['priority']?.toString() ?? 
                    'N/A';

    final status = map['Status']?.toString() ?? 
                  map['status']?.toString() ?? 
                  'pending';

    final description = map['description']?.toString() ?? 
                       map['Description']?.toString() ?? 
                       map['remarks']?.toString() ?? 
                       'No description';

    final action = map['followup Action']?.toString() ?? 
                  map['Followup_Action']?.toString() ?? 
                  map['followup_action']?.toString() ?? 
                  map['action']?.toString() ?? 
                  'No action';

    final createdOn = map['created on']?.toString() ?? 
                     map['Created_On']?.toString() ?? 
                     map['created_on']?.toString() ?? '';

    final refId = map['RefID']?.toString() ?? 
                 map['Ref_ID']?.toString() ?? 
                 map['ref_id']?.toString() ?? 
                 map['id']?.toString() ?? 
                 DateTime.now().millisecondsSinceEpoch.toString();

    return FollowupItem(
      id: refId,
      clientName: clientName,
      date: _parseDateSafely(followupDate),
      activity: activity,
      priority: priority,
      status: status,
      description: description,
      action: action,
      createdOn: createdOn,
      originalDate: followupDate,
    );
  }

  static DateTime _parseDateSafely(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty || dateStr == 'null') {
      return DateTime.now();
    }

    try {
      // Handle DD-MMM-YY format (same as followup list page)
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
      } else {
        return DateTime.parse(dateStr);
      }
    } catch (e) {
      debugPrint('Error parsing followup date: $dateStr - $e');
    }
    
    return DateTime.now();
  }
}

enum UrgencyLevel { none, low, medium, high, critical }

/// FIXED: ReminderAnalysis class with the missing urgentCount getter
class ReminderAnalysis {
  final List<FollowupItem> overdue;
  final List<FollowupItem> today;
  final List<FollowupItem> upcoming;
  final List<FollowupItem> critical;
  final UrgencyLevel urgencyLevel;
  final int totalActiveItems;

  const ReminderAnalysis({
    required this.overdue,
    required this.today,
    required this.upcoming,
    required this.critical,
    required this.urgencyLevel,
    required this.totalActiveItems,
  });

  bool get hasUrgentItems => 
    urgencyLevel == UrgencyLevel.high || 
    urgencyLevel == UrgencyLevel.critical;

  bool get hasAnyItems => totalActiveItems > 0;

  /// ADDED: Missing urgentCount getter
  int get urgentCount => overdue.length + today.length;

  /// Additional getters for better dashboard integration
  int get overdueCount => overdue.length;
  int get todayCount => today.length;
  int get upcomingCount => upcoming.length;
  int get criticalCount => critical.length;
  
  bool get hasOverdue => overdue.isNotEmpty;
  bool get hasToday => today.isNotEmpty;
  bool get hasCritical => critical.isNotEmpty;

  /// Get high priority items count
  int get highPriorityCount => 
    overdue.where((item) => item.isHighPriority).length + 
    today.where((item) => item.isHighPriority).length + 
    upcoming.where((item) => item.isHighPriority).length;

  /// Factory method to create from DataService response
  factory ReminderAnalysis.fromMap(Map<String, dynamic> map) {
    return ReminderAnalysis(
      overdue: (map['overdueItems'] as List<dynamic>?)
          ?.map((item) => FollowupItem.fromMap(item as Map<String, dynamic>))
          .toList() ?? [],
      today: (map['todayItems'] as List<dynamic>?)
          ?.map((item) => FollowupItem.fromMap(item as Map<String, dynamic>))
          .toList() ?? [],
      upcoming: (map['upcomingItems'] as List<dynamic>?)
          ?.map((item) => FollowupItem.fromMap(item as Map<String, dynamic>))
          .toList() ?? [],
      critical: [], // Will be calculated in SmartReminderSystem
      urgencyLevel: _parseUrgencyLevel(map['hasUrgent'] as bool? ?? false, 
                                     map['urgentCount'] as int? ?? 0),
      totalActiveItems: map['total'] as int? ?? 0,
    );
  }

  static UrgencyLevel _parseUrgencyLevel(bool hasUrgent, int urgentCount) {
    if (!hasUrgent) return UrgencyLevel.none;
    if (urgentCount >= 5) return UrgencyLevel.critical;
    if (urgentCount >= 3) return UrgencyLevel.high;
    if (urgentCount >= 1) return UrgencyLevel.medium;
    return UrgencyLevel.low;
  }
}

/// Enhanced SmartReminderSystem matching followup list page logic
class SmartReminderSystem {
  static ReminderAnalysis analyzeReminders(List<FollowupItem> followups) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Use the same categorization logic as followup list page
    final overdue = followups.where((f) => f.isOverdue).toList();
    final todayItems = followups.where((f) => f.isToday).toList();
    final upcoming = followups.where((f) => f.isUpcoming).toList();
    
    // Enhanced critical items detection based on followup list priorities
    final criticalItems = followups.where((f) {
      // High priority overdue items
      if (f.isOverdue && f.priority.toLowerCase() == 'high') return true;
      
      // Items overdue by more than 3 days (regardless of priority)
      if (f.isOverdue) {
        final daysPastDue = today.difference(f.date).inDays;
        if (daysPastDue > 3) return true;
      }
      
      // High priority items due today
      if (f.isToday && f.priority.toLowerCase() == 'high') return true;
      
      return false;
    }).toList();
    
    final urgencyLevel = _calculateUrgencyLevel(overdue, todayItems, criticalItems, followups);
    
    return ReminderAnalysis(
      overdue: overdue,
      today: todayItems,
      upcoming: upcoming,
      critical: criticalItems,
      urgencyLevel: urgencyLevel,
      totalActiveItems: overdue.length + todayItems.length + upcoming.length,
    );
  }

  static UrgencyLevel _calculateUrgencyLevel(
    List<FollowupItem> overdue,
    List<FollowupItem> today,
    List<FollowupItem> critical,
    List<FollowupItem> allFollowups,
  ) {
    // Critical level: High priority overdue or many critical items
    if (critical.length >= 3) return UrgencyLevel.critical;
    if (critical.any((f) => f.priority.toLowerCase() == 'high' && f.isOverdue)) {
      return UrgencyLevel.critical;
    }
    
    // High level: Many overdue items or high priority today
    if (overdue.length >= 5) return UrgencyLevel.high;
    if (overdue.length >= 3 && today.any((f) => f.priority.toLowerCase() == 'high')) {
      return UrgencyLevel.high;
    }
    
    // Medium level: Some overdue or many due today
    if (overdue.isNotEmpty && today.length >= 2) return UrgencyLevel.medium;
    if (overdue.length >= 2) return UrgencyLevel.medium;
    if (today.length >= 4) return UrgencyLevel.medium;
    
    // Low level: Few items due today
    if (today.isNotEmpty || overdue.length == 1) return UrgencyLevel.low;
    
    return UrgencyLevel.none;
  }

  static String generateReminderMessage(ReminderAnalysis analysis) {
    final overdue = analysis.overdue.length;
    final today = analysis.today.length;
    final critical = analysis.critical.length;
    final upcoming = analysis.upcoming.length;
    
    // Use followup list style messaging
    switch (analysis.urgencyLevel) {
      case UrgencyLevel.critical:
        if (critical > 0) {
          return '🚨 $critical critical follow-up${critical > 1 ? 's' : ''} need immediate attention!';
        }
        return '🚨 Multiple high-priority items require immediate action';
        
      case UrgencyLevel.high:
        if (overdue > 0 && today > 0) {
          return '⚠️ $overdue overdue, $today due today - action required';
        } else if (overdue > 0) {
          return '⚠️ $overdue overdue follow-up${overdue > 1 ? 's' : ''} need attention';
        }
        return '⚠️ High priority items require attention';
        
      case UrgencyLevel.medium:
        if (overdue > 0 && today > 0) {
          return '📋 $overdue overdue, $today due today';
        } else if (overdue > 0) {
          return '📋 $overdue overdue follow-up${overdue > 1 ? 's' : ''}';
        } else if (today > 0) {
          return '📅 $today follow-up${today > 1 ? 's' : ''} scheduled for today';
        }
        return '📋 Several items need attention';
        
      case UrgencyLevel.low:
        if (today > 0) {
          return '✅ $today task${today > 1 ? 's' : ''} for today';
        } else if (upcoming > 0) {
          return '📅 $upcoming upcoming follow-up${upcoming > 1 ? 's' : ''}';
        }
        return '✅ Few items to handle';
        
      case UrgencyLevel.none:
        if (upcoming > 0) {
          return '🎉 All caught up! $upcoming upcoming task${upcoming > 1 ? 's' : ''}';
        }
        return '🎉 All caught up! No urgent tasks';
    }
  }

  // New method to get priority-based styling with better text readability
  static Map<String, dynamic> getPriorityBasedStyling(ReminderAnalysis analysis) {
    final highPriorityOverdue = analysis.overdue.where((f) => f.priority.toLowerCase() == 'high').length;
    final highPriorityToday = analysis.today.where((f) => f.priority.toLowerCase() == 'high').length;
    
    return {
      'showPulse': analysis.urgencyLevel == UrgencyLevel.critical || highPriorityOverdue > 0,
      'primaryColor': _getPrimaryColor(analysis.urgencyLevel, highPriorityOverdue > 0),
      'backgroundColor': _getBackgroundColor(analysis.urgencyLevel, highPriorityOverdue > 0),
      'iconData': _getIconData(analysis.urgencyLevel, highPriorityOverdue > 0),
      'borderColor': _getBorderColor(analysis.urgencyLevel, highPriorityOverdue > 0),
      'textColor': _getTextColor(analysis.urgencyLevel, highPriorityOverdue > 0),
      'messageTextColor': _getMessageTextColor(analysis.urgencyLevel, highPriorityOverdue > 0),
    };
  }
  
  static Color _getPrimaryColor(UrgencyLevel level, bool hasHighPriorityOverdue) {
    if (hasHighPriorityOverdue) return const Color(0xFFD32F2F); // Red for high priority overdue
    
    switch (level) {
      case UrgencyLevel.critical:
        return const Color(0xFFD32F2F); // Red
      case UrgencyLevel.high:
        return const Color(0xFFFF6F00); // Orange
      case UrgencyLevel.medium:
        return const Color(0xFF1976D2); // Blue
      case UrgencyLevel.low:
        return const Color(0xFF388E3C); // Green
      case UrgencyLevel.none:
        return const Color(0xFF4CAF50); // Light Green
    }
  }
  
  static List<Color> _getBackgroundColor(UrgencyLevel level, bool hasHighPriorityOverdue) {
    if (hasHighPriorityOverdue) {
      return [const Color(0xFFFFEBEE), const Color(0xFFFFCDD2)]; // Red tint
    }
    
    switch (level) {
      case UrgencyLevel.critical:
        return [const Color(0xFFFFEBEE), const Color(0xFFFFCDD2)]; // Red tint
      case UrgencyLevel.high:
        return [const Color(0xFFFFF3E0), const Color(0xFFFFE0B2)]; // Orange tint
      case UrgencyLevel.medium:
        return [const Color(0xFFE3F2FD), const Color(0xFFBBDEFB)]; // Blue tint
      case UrgencyLevel.low:
        return [const Color(0xFFE8F5E9), const Color(0xFFC8E6C9)]; // Green tint
      case UrgencyLevel.none:
        return [const Color(0xFFE8F5E9), const Color(0xFFC8E6C9)]; // Green tint
    }
  }
  
  static IconData _getIconData(UrgencyLevel level, bool hasHighPriorityOverdue) {
    if (hasHighPriorityOverdue) return Icons.priority_high_rounded;
    
    switch (level) {
      case UrgencyLevel.critical:
        return Icons.warning_rounded;
      case UrgencyLevel.high:
        return Icons.notifications_active_rounded;
      case UrgencyLevel.medium:
        return Icons.schedule_rounded;
      case UrgencyLevel.low:
        return Icons.event_note_rounded;
      case UrgencyLevel.none:
        return Icons.check_circle_outline_rounded;
    }
  }
  
  static Color _getBorderColor(UrgencyLevel level, bool hasHighPriorityOverdue) {
    return _getPrimaryColor(level, hasHighPriorityOverdue).withOpacity(0.3);
  }

  // NEW: High contrast text colors for better readability
  static Color _getTextColor(UrgencyLevel level, bool hasHighPriorityOverdue) {
    if (hasHighPriorityOverdue) return AppColors.overdueText;
    
    switch (level) {
      case UrgencyLevel.critical:
        return AppColors.overdueText; // Dark red
      case UrgencyLevel.high:
        return AppColors.todayText; // Dark orange
      case UrgencyLevel.medium:
        return AppColors.upcomingText; // Dark blue
      case UrgencyLevel.low:
        return AppColors.normalText; // Dark green
      case UrgencyLevel.none:
        return AppColors.normalText; // Dark green
    }
  }

  // NEW: Message text colors for better contrast
  static Color _getMessageTextColor(UrgencyLevel level, bool hasHighPriorityOverdue) {
    if (hasHighPriorityOverdue) return AppColors.overdueText.withOpacity(0.8);
    
    switch (level) {
      case UrgencyLevel.critical:
        return AppColors.overdueText.withOpacity(0.8);
      case UrgencyLevel.high:
        return AppColors.todayText.withOpacity(0.8);
      case UrgencyLevel.medium:
        return AppColors.upcomingText.withOpacity(0.8);
      case UrgencyLevel.low:
        return AppColors.normalText.withOpacity(0.8);
      case UrgencyLevel.none:
        return AppColors.normalText.withOpacity(0.8);
    }
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> with TickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String salesPersonName = '';
  String companyName = '';
  String branchName = '';
  String userName = '';
  
  List<FollowupItem> followupData = [];
  bool isLoadingFollowups = true;
  
  List<CallDataPoint> callData = [];
  Map<DateTime, int> dailyCallData = {};
  bool isLoadingCalls = true;
  
  bool hasDataLoaded = false;
  bool isRefreshing = false;
  String? errorMessage;
  
  bool _isOnline = true;
  late StreamSubscription<ConnectivityResult> _connectivitySubscription;
  
  bool isWeeklyView = true;
  DateTime currentWeekStart = _getCurrentWeekStart();
  DateTime currentMonth = DateTime.now();
  
  late ScrollController _scrollController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late AnimationController _barAnimationController;
  late PageController _weeklyPageController;
  late PageController _monthlyPageController;
  
  DateTime? _selectedDate;
  List<CallItem> _selectedDateCalls = [];
  bool _showCallDetails = false;
  bool _isLoadingCallDetails = false;
  late AnimationController _detailsAnimationController;
  late Animation<double> _detailsSlideAnimation;

  Timer? _refreshDebounce;

  Map<int, List<CallDataPoint>> _weeklyChartData = {};
  Map<int, Map<DateTime, int>> _monthlyChartData = {};
  int _currentWeekIndex = 1000;
  int _currentMonthIndex = 1000;

  static DateTime _getCurrentWeekStart() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysSinceSunday = now.weekday % 7;
    return today.subtract(Duration(days: daysSinceSunday));
  }

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _initializeAnimations();
    _initializeConnectivity();
    _initializeDashboard();
  }

  void _initializeControllers() {
    _scrollController = ScrollController();
    _weeklyPageController = PageController(initialPage: _currentWeekIndex);
    _monthlyPageController = PageController(initialPage: _currentMonthIndex);
  }

  void _initializeAnimations() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _barAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..forward();

    _detailsAnimationController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _detailsSlideAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _detailsAnimationController, curve: Curves.easeInOut),
    );
  }

  void _initializeConnectivity() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((ConnectivityResult result) {
      setState(() {
        _isOnline = result != ConnectivityResult.none;
      });
    });
    
    _checkConnectivity();
  }

  Future<void> _checkConnectivity() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    setState(() {
      _isOnline = connectivityResult != ConnectivityResult.none;
    });
  }

  Future<void> _initializeDashboard() async {
    await _loadUserData();
    if (!mounted) return;
    await Future.wait([
      _loadFollowupData(),
      _loadCallData(),
    ]);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _weeklyPageController.dispose();
    _monthlyPageController.dispose();
    _pulseController.dispose();
    _barAnimationController.dispose();
    _detailsAnimationController.dispose();
    _connectivitySubscription.cancel();
    _refreshDebounce?.cancel();
    super.dispose();
  }

  Widget _buildWithErrorBoundary(Widget child) {
    return Builder(
      builder: (context) {
        try {
          return child;
        } catch (e, s) {
          debugPrint('Error in widget: $e\n$s');
          return _buildErrorWidget('An unexpected error occurred in the UI');
        }
      },
    );
  }

  Widget _buildErrorWidget(String error) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 48, color: AppColors.error),
          const SizedBox(height: 12),
          Text(
            error,
            style: const TextStyle(color: AppColors.error, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _refreshDashboard,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
  
  Future<void> _loadUserData() async {
    if (!mounted) return;
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      await dataService.loadSession();
      if (mounted) {
        setState(() {
          salesPersonName = dataService.salesPersonName ?? 'Sales Person';
          companyName = dataService.companyName ?? 'Company';
          branchName = dataService.branchName ?? 'Branch';
          userName = dataService.userName ?? 'User';
          hasDataLoaded = true;
          errorMessage = null;
        });
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      if (mounted) {
        setState(() {
          hasDataLoaded = true;
          errorMessage = 'Failed to load user data';
        });
      }
    }
  }

  /// Enhanced followup data loading using the complete updated DataService
  Future<void> _loadFollowupData() async {
    if (!mounted) return;
    setState(() {
      isLoadingFollowups = true;
      errorMessage = null;
    });
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      debugPrint('🔄 Loading followup data for dashboard using enhanced DataService...');
      
      // Use the enhanced getFollowupData method from updated DataService
      final followupApiData = await dataService.getFollowupData(forceRefresh: false);
      
      debugPrint('📋 Enhanced followup data loaded: ${followupApiData.length} total items');
      
      if (mounted) {
        // Map the enhanced API data structure to FollowupItem
        final followupItems = followupApiData.map((item) {
          return FollowupItem.fromMap(item);
        }).toList();
        
        // Filter out completed items (matching followup list page logic)
        final activeFollowupItems = followupItems.where((item) {
          return item.status.toLowerCase() != 'completed' && 
                 item.status.toLowerCase() != 'done' &&
                 item.status.toLowerCase() != 'closed';
        }).toList();
        
        // Sort by priority and date (matching followup list page)
        activeFollowupItems.sort((a, b) {
          // First sort by overdue status
          if (a.isOverdue && !b.isOverdue) return -1;
          if (!a.isOverdue && b.isOverdue) return 1;
          
          // Then by priority
          final priorityCompare = b.priorityLevel.compareTo(a.priorityLevel);
          if (priorityCompare != 0) return priorityCompare;
          
          // Finally by date
          return a.date.compareTo(b.date);
        });
        
        setState(() {
          followupData = activeFollowupItems;
          isLoadingFollowups = false;
        });
        
        debugPrint('✅ Enhanced dashboard followup data processed:');
        debugPrint('   Total active: ${activeFollowupItems.length}');
        debugPrint('   Overdue: ${activeFollowupItems.where((item) => item.isOverdue).length}');
        debugPrint('   Today: ${activeFollowupItems.where((item) => item.isToday).length}');
        debugPrint('   Upcoming: ${activeFollowupItems.where((item) => item.isUpcoming).length}');
        debugPrint('   High Priority: ${activeFollowupItems.where((item) => item.isHighPriority).length}');
      }
    } catch (e) {
      debugPrint('❌ Error loading enhanced followup data for dashboard: $e');
      if (mounted) {
        setState(() {
          followupData = [];
          isLoadingFollowups = false;
          errorMessage = _isOnline ? 'Failed to load followup data' : 'No internet connection';
        });
      }
    }
  }

  Future<void> _loadCallData() async {
    if (!mounted) return;
    setState(() {
      isLoadingCalls = true;
      errorMessage = null;
    });
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      debugPrint('🔄 Loading call data for dashboard...');
      
      final batchData = await dataService.batchFetchDashboardData(
        forceRefresh: false,
        specificWeek: currentWeekStart,
        specificMonth: currentMonth,
      );
      
      if (mounted && batchData.isNotEmpty) {
        final weeklyData = batchData['weeklyCallData'] ?? [];
        final weeklyCallData = weeklyData.map((e) => CallDataPoint.fromMap(e)).toList();
        
        Map<DateTime, int> monthlyData = {};
        if (batchData.containsKey('monthlyCallData')) {
          final monthlyItems = batchData['monthlyCallData'] ?? [];
          for (var item in monthlyItems) {
            try {
              final date = DateTime.parse(item['date']);
              final normalizedDate = DateTime(date.year, date.month, date.day);
              monthlyData[normalizedDate] = item['calls'] as int? ?? 0;
            } catch (e) {
              debugPrint('Error parsing monthly data item: $e');
            }
          }
        }
        
        if (weeklyCallData.isEmpty) {
          debugPrint('⚠️  Batch fetch incomplete, using fallback methods');
          
          final results = await Future.wait([
            dataService.getWeeklyCallData(currentWeekStart, forceRefresh: false),
            dataService.getDailyCallData(currentMonth, forceRefresh: false),
          ]);
          
          final fallbackWeeklyData = (results[0] as List<Map<String, dynamic>>)
              .map((e) => CallDataPoint.fromMap(e)).toList();
          final fallbackMonthlyData = results[1] as Map<DateTime, int>;
          
          setState(() {
            callData = fallbackWeeklyData;
            dailyCallData = Map.fromEntries(fallbackMonthlyData.entries.map((e) {
              final normalizedDate = DateTime(e.key.year, e.key.month, e.key.day);
              return MapEntry(normalizedDate, e.value);
            }));
            
            _weeklyChartData[_currentWeekIndex] = callData;
            _monthlyChartData[_currentMonthIndex] = dailyCallData;
            isLoadingCalls = false;
          });
        } else {
          setState(() {
            callData = weeklyCallData;
            dailyCallData = monthlyData;
            
            _weeklyChartData[_currentWeekIndex] = callData;
            _monthlyChartData[_currentMonthIndex] = dailyCallData;
            isLoadingCalls = false;
          });
        }
        
        debugPrint('✅ Dashboard call data loaded successfully');
        debugPrint('   Weekly data: ${callData.length} days');
        debugPrint('   Monthly data: ${dailyCallData.length} days with calls');
      }
    } catch (e) {
      debugPrint('❌ Error loading call data: $e');
      if (mounted) {
        setState(() {
          callData = [];
          dailyCallData = {};
          isLoadingCalls = false;
          errorMessage = _isOnline ? 'Failed to load call data' : 'No internet connection';
        });
      }
    }
  }

  Future<void> _loadWeeklyDataForIndex(int index) async {
    if (_weeklyChartData.containsKey(index)) return;
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final weekOffset = index - 1000;
      final weekStart = _getCurrentWeekStart().add(Duration(days: weekOffset * 7));
      if (weekStart.isAfter(_getCurrentWeekStart())) return;
      
      debugPrint('📅 Loading weekly data for index $index (${weekStart.toIso8601String().split('T')[0]})');
      
      final weeklyData = await dataService.getWeeklyCallData(weekStart, forceRefresh: false);
      
      if (mounted) {
        setState(() {
          _weeklyChartData[index] = weeklyData.map((e) => CallDataPoint.fromMap(e)).toList();
        });
        debugPrint('✅ Weekly data loaded for index $index: ${weeklyData.length} days');
      }
    } catch (e) {
      debugPrint('❌ Error loading weekly data for index $index: $e');
    }
  }

  Future<void> _loadMonthlyDataForIndex(int index) async {
    if (_monthlyChartData.containsKey(index)) return;
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final monthOffset = index - 1000;
      final monthStart = DateTime(DateTime.now().year, DateTime.now().month + monthOffset, 1);
      final currentMonthStart = DateTime(DateTime.now().year, DateTime.now().month, 1);
      if (monthStart.isAfter(currentMonthStart)) return;
      
      debugPrint('📅 Loading monthly data for index $index (${monthStart.year}-${monthStart.month.toString().padLeft(2, '0')})');
      
      final monthlyData = await dataService.getDailyCallData(monthStart, forceRefresh: false);
      
      if (mounted) {
        final normalizedMonthlyData = <DateTime, int>{};
        monthlyData.forEach((date, count) {
          final normalizedDate = DateTime(date.year, date.month, date.day);
          normalizedMonthlyData[normalizedDate] = count;
        });
        setState(() {
          _monthlyChartData[index] = normalizedMonthlyData;
        });
        debugPrint('✅ Monthly data loaded for index $index: ${normalizedMonthlyData.length} days with calls');
      }
    } catch (e) {
      debugPrint('❌ Error loading monthly data for index $index: $e');
    }
  }

  void _showProfileDialog() {
    final dataService = Provider.of<DataService>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: EdgeInsets.zero,
        contentPadding: const EdgeInsets.all(24),
        title: Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
            borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.white,
                radius: 20,
                child: Icon(Icons.person, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Profile Information', 
                  style: TextStyle(
                    color: Colors.white, 
                    fontSize: 18, 
                    fontWeight: FontWeight.bold
                  )
                ),
              ),
              // ADDED: Close icon button matching call list style
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProfileRow('Sales Person', dataService.salesPersonName ?? ''),
                _buildProfileRow('Company Name', dataService.companyName ?? ''),
                _buildProfileRow('Branch', dataService.branchName ?? ''),
                _buildProfileRow('User Name', dataService.userName ?? ''),
              ],
            ),
          ),
        ),
        // REMOVED: Close button from actions since we now have the X icon
        actions: const [],
      ),
    );
  }


  Widget _buildProfileRow(String label, String value) {
    final hasValue = value.isNotEmpty;
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              hasValue ? value : '',
              style: TextStyle(
                fontSize: 14,
                color: hasValue ? AppColors.textPrimary : Colors.grey,
                fontWeight: hasValue ? FontWeight.w500 : FontWeight.normal,
                height: 1.1,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    final items = [
      ['Call List', '/callList', FontAwesomeIcons.phone, AppColors.primary],
      ['Call Entry', '/callEntry', FontAwesomeIcons.phoneVolume, AppColors.success],
      ['Client List', '/clientList', FontAwesomeIcons.users, AppColors.warning],
      ['Client Create', '/clientCreate', FontAwesomeIcons.userPlus, const Color(0xFF651FFF)],
      ['Outstandings', '/outstandings', FontAwesomeIcons.wallet, const Color(0xFF00B8D4)],
      ['Follow-up', '/followupList', FontAwesomeIcons.solidFlag, AppColors.error],
    ];

    return Drawer(
      backgroundColor: AppColors.drawerBackground,
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          UserAccountsDrawerHeader(
            accountName: Text(salesPersonName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            accountEmail: Text('$companyName • $branchName'),
            currentAccountPicture: const CircleAvatar(
              backgroundColor: Colors.white, 
              child: Icon(Icons.person, size: 40, color: AppColors.primaryDark)
            ),
            decoration: const BoxDecoration(color: AppColors.primary),
          ),
          ...items.map((item) => ListTile(
            leading: Icon(item[2] as IconData, color: AppColors.primaryDark, size: 20),
            title: Text(item[0] as String, style: const TextStyle(color: AppColors.textPrimary)),
            onTap: () => _navigateTo(context, item[1] as String),
          )),
          const Divider(color: AppColors.cardBorder),
          ListTile(
            leading: const Icon(Icons.person_outline, color: AppColors.primaryDark, size: 20),
            title: const Text('Profile', style: TextStyle(color: AppColors.textPrimary)),
            onTap: () {
              Navigator.pop(context);
              _showProfileDialog();
            },
          ),
          const Divider(color: AppColors.cardBorder),
          ListTile(
            leading: const Icon(Icons.logout, color: AppColors.error),
            title: const Text('Logout', style: TextStyle(color: AppColors.textPrimary)),
            onTap: () {
              Navigator.pop(context);
              _logout(context);
            },
          ),
        ],
      ),
    );
  }

  Widget buildDashboardItem(BuildContext context, String label, String route, IconData iconData, Color color, double iconSize) {
    return Semantics(
      label: '$label navigation button',
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.pushNamed(context, route),
          borderRadius: BorderRadius.circular(12),
          splashColor: color.withOpacity(0.2),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(iconData, size: iconSize * 0.8, color: color),
                SizedBox(height: iconSize * 0.15),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textPrimary, letterSpacing: 0.1),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  int _getCrossAxisCount(double width) {
    if (width < 600) return 3;
    if (width < 900) return 4;
    return 6;
  }

  /// Enhanced modern reminder app bar with improved text readability
  Widget _buildModernReminderAppBar() {
    if (isLoadingFollowups && followupData.isEmpty) {
      return _buildLoadingReminderBar();
    }
    final analysis = SmartReminderSystem.analyzeReminders(followupData);
    if (!analysis.hasAnyItems) {
      return _buildAllClearReminderBar();
    }
    return _buildActiveReminderBar(analysis);
  }

  Widget _buildActiveReminderBar(ReminderAnalysis analysis) {
    final styling = SmartReminderSystem.getPriorityBasedStyling(analysis);
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: styling['backgroundColor'] as List<Color>,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: styling['borderColor'] as Color, 
          width: 1.5
        ),
        boxShadow: [
          BoxShadow(
            color: (styling['primaryColor'] as Color).withOpacity(0.1), 
            blurRadius: 15, 
            offset: const Offset(0, 5)
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: InkWell(
            onTap: () => Navigator.pushNamed(context, '/followupList'),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ScaleTransition(
                    scale: styling['showPulse'] 
                      ? _pulseAnimation 
                      : const AlwaysStoppedAnimation(1.0),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: styling['primaryColor'] as Color,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: (styling['primaryColor'] as Color).withOpacity(0.4), 
                            blurRadius: 12, 
                            offset: const Offset(0, 4)
                          )
                        ],
                      ),
                      child: Icon(
                        styling['iconData'] as IconData, 
                        color: Colors.white, 
                        size: 24
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getReminderTitle(analysis),
                          style: TextStyle(
                            fontSize: 16, 
                            fontWeight: FontWeight.w800, 
                            color: styling['textColor'] as Color, // IMPROVED: High contrast text
                          ),
                        ),
                        const SizedBox(height: 4), 
                        Text(
                          SmartReminderSystem.generateReminderMessage(analysis), 
                          style: TextStyle(
                            fontSize: 13, 
                            fontWeight: FontWeight.w600, // IMPROVED: Bolder text
                            color: styling['messageTextColor'] as Color, // IMPROVED: High contrast message text
                          )
                        ),
                        if (analysis.critical.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _buildPriorityBreakdown(analysis),
                        ],
                        if (analysis.overdue.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _buildQuickFollowupPreview(analysis.overdue.take(2).toList(), 'Overdue', AppColors.overdueText),
                        ] else if (analysis.today.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _buildQuickFollowupPreview(analysis.today.take(2).toList(), 'Today', AppColors.todayText),
                        ],
                      ],
                    ),
                  ),
                  _buildReminderActionButton(
                    Icons.visibility_rounded, 
                    styling['primaryColor'] as Color, 
                    () => Navigator.pushNamed(context, '/followupList')
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickFollowupPreview(List<FollowupItem> items, String category, Color categoryColor) {
    if (items.isEmpty) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85), // IMPROVED: Better background for readability
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: categoryColor.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$category:',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: categoryColor, // IMPROVED: Category-specific color
            ),
          ),
          const SizedBox(height: 4),
          ...items.map((item) => Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: item.isHighPriority ? AppColors.error : categoryColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.clientName,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textPrimary, // IMPROVED: Dark text for better readability
                      fontWeight: FontWeight.w600, // IMPROVED: Bolder text
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (item.isHighPriority)
                  const Icon(
                    Icons.priority_high,
                    size: 12,
                    color: AppColors.error,
                  ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  String _getReminderTitle(ReminderAnalysis analysis) {
    switch (analysis.urgencyLevel) {
      case UrgencyLevel.critical:
        return '🚨 Critical Follow-ups';
      case UrgencyLevel.high:
        return '⚠️ Urgent Follow-ups';
      case UrgencyLevel.medium:
        return '📋 Follow-ups Due';
      case UrgencyLevel.low:
        return '📅 Today\'s Tasks';
      case UrgencyLevel.none:
        return '✅ All Clear';
    }
  }

  Widget _buildPriorityBreakdown(ReminderAnalysis analysis) {
    final highPriorityOverdue = analysis.overdue.where((f) => f.priority.toLowerCase() == 'high').length;
    final highPriorityToday = analysis.today.where((f) => f.priority.toLowerCase() == 'high').length;
    
    if (highPriorityOverdue == 0 && highPriorityToday == 0) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9), // IMPROVED: Better background
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.error.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.priority_high, size: 12, color: AppColors.error),
          const SizedBox(width: 4),
          Text(
            '${highPriorityOverdue + highPriorityToday} high priority',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700, // IMPROVED: Bolder text
              color: AppColors.error, // IMPROVED: Dark red for better contrast
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingReminderBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFF3E5F5), Color(0xFFE1BEE7)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF9C27B0).withOpacity(0.3), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFFAB47BC), Color(0xFF9C27B0)]),
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            child: const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('⏳ Loading Reminders', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF4A148C))),
                SizedBox(height: 4),
                Text('Checking for pending follow-ups...', style: TextStyle(fontSize: 13, color: Color(0xFF6A1B9A), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAllClearReminderBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.success.withOpacity(0.3), width: 1.5),
        boxShadow: [BoxShadow(color: AppColors.success.withOpacity(0.1), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, '/followupList'),
        borderRadius: BorderRadius.circular(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF66BB6A), AppColors.success]),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: AppColors.success.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 3))],
              ),
              child: const Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('✨ All Clear!', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E7D32))),
                  SizedBox(height: 4),
                  Text('No urgent follow-ups today. Great work!', style: TextStyle(fontSize: 13, color: Color(0xFF388E3C), fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, '/followupList'),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFA5D6A7), 
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
              ),
              child: const Text('View All', style: TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReminderActionButton(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: Icon(icon, color: Colors.white, size: 16),
      ),
    );
  }

  Widget _buildQuickActionsSection(double width, int crossAxisCount, double iconSize, List items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text("Quick Actions", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ),
        const SizedBox(height: 15),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder, width: 1.5),
            boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 4))],
          ),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) {
              return buildDashboardItem(context, items[index][0] as String, items[index][1] as String, items[index][2] as IconData, items[index][3] as Color, iconSize);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCallActivityViewSelector() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _setViewMode(false),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: isWeeklyView ? AppColors.primary : Colors.transparent, width: 3)),
                ),
                child: Text(
                  'Week',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, fontWeight: isWeeklyView ? FontWeight.bold : FontWeight.normal, color: isWeeklyView ? AppColors.primary : AppColors.textSecondary),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _setViewMode(true),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: !isWeeklyView ? AppColors.primary : Colors.transparent, width: 3)),
                ),
                child: Text(
                  'Month',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, fontWeight: !isWeeklyView ? FontWeight.bold : FontWeight.normal, color: !isWeeklyView ? AppColors.primary : AppColors.textSecondary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _setViewMode(bool isMonthly) {
    final bool newIsWeeklyView = !isMonthly;
    if (newIsWeeklyView == isWeeklyView) return;
    _closeCallDetails();
    setState(() {
      isWeeklyView = newIsWeeklyView;
      _barAnimationController.reset();
      _barAnimationController.forward();
    });
  }

  Widget _buildSwipeableMonthlyBubbleChart() {
    return SizedBox(
      height: 350,
      child: PageView.builder(
        controller: _monthlyPageController,
        onPageChanged: (index) {
          if (index > 1000) {
            _monthlyPageController.jumpToPage(1000);
            return;
          }
          if (mounted) {
            setState(() {
              _currentMonthIndex = index;
              final monthOffset = index - 1000;
              currentMonth = DateTime(DateTime.now().year, DateTime.now().month + monthOffset, 1);
            });
            _loadMonthlyDataForIndex(index - 1);
          }
        },
        itemBuilder: (context, index) {
          final monthOffset = index - 1000;
          final targetMonth = DateTime(DateTime.now().year, DateTime.now().month + monthOffset, 1);
          if (targetMonth.isAfter(DateTime(DateTime.now().year, DateTime.now().month, 1))) {
            return Container();
          }
          return FutureBuilder(
            future: _ensureMonthlyDataLoaded(index),
            builder: (context, snapshot) {
              final monthData = _monthlyChartData[index] ?? {};
              final bool isLastMonth = index >= 1000;
              return _buildMonthlyBubbleChartContent(targetMonth, monthData, isLastMonth);
            },
          );
        },
      ),
    );
  }

  Widget _buildSwipeableWeeklyBarChart() {
    return SizedBox(
      height: 150,
      child: PageView.builder(
        controller: _weeklyPageController,
        onPageChanged: (index) {
          if (index > 1000) {
            _weeklyPageController.jumpToPage(1000);
            return;
          }
          if (mounted) {
            setState(() {
              _currentWeekIndex = index;
              final weekOffset = index - 1000;
              currentWeekStart = _getCurrentWeekStart().add(Duration(days: weekOffset * 7));
            });
            _loadWeeklyDataForIndex(index - 1);
          }
        },
        itemBuilder: (context, index) {
          final weekOffset = index - 1000;
          final targetWeekStart = _getCurrentWeekStart().add(Duration(days: weekOffset * 7));
          if (targetWeekStart.isAfter(_getCurrentWeekStart())) {
            return Container();
          }
          return FutureBuilder(
            future: _ensureWeeklyDataLoaded(index),
            builder: (context, snapshot) {
              final weekData = _weeklyChartData[index] ?? [];
              final bool isLastWeek = index >= 1000;
              return Column(
                children: [
                  Row(
                    children: [
                      _buildNavButton(Icons.chevron_left, _navigatePrevious),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                          decoration: BoxDecoration(color: const Color(0xFFF1F8E9), borderRadius: BorderRadius.circular(8)),
                          child: Text(_formatWeekPeriod(targetWeekStart), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF558B2F))),
                        ),
                      ),
                      _buildNavButton(Icons.chevron_right, isLastWeek ? null : _navigateNext),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(child: _buildWeeklyBarChartContent(weekData)),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _ensureWeeklyDataLoaded(int index) async {
    if (!_weeklyChartData.containsKey(index)) {
      await _loadWeeklyDataForIndex(index);
    }
  }

  Future<void> _ensureMonthlyDataLoaded(int index) async {
    if (!_monthlyChartData.containsKey(index)) {
      await _loadMonthlyDataForIndex(index);
    }
  }

  Widget _buildMonthlyBubbleChartContent(DateTime targetMonth, Map<DateTime, int> monthData, bool isLastMonth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInMonth = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final firstDayOfMonth = DateTime(targetMonth.year, targetMonth.month, 1);
    final startWeekday = firstDayOfMonth.weekday % 7;
    
    final totalCalls = monthData.values.fold<int>(0, (sum, calls) => sum + calls);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        children: [
          Row(
            children: [
              _buildNavButton(Icons.chevron_left, _navigatePrevious),
              Expanded(
                child: Column(
                  children: [
                    Text(_formatMonth(targetMonth), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 4),
                    Text('$totalCalls Calls', style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              _buildNavButton(Icons.chevron_right, isLastMonth ? null : _navigateNext),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text('Sun', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Mon', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Tue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Wed', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Thu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Fri', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Sat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 1),
              itemCount: daysInMonth + startWeekday,
              itemBuilder: (context, index) {
                if (index < startWeekday) return const SizedBox.shrink();
                final day = index - startWeekday + 1;
                final date = DateTime(targetMonth.year, targetMonth.month, day);
                final normalizedDate = DateTime(date.year, date.month, date.day);
                final calls = monthData[normalizedDate] ?? 0;
                final isToday = _isSameDay(date, today);
                return _buildImprovedBubbleDay(day, calls, calls, isToday, date);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImprovedBubbleDay(int day, int calls, int maxCalls, bool isToday, DateTime date) {
    if (calls == 0) {
      return Container(
        decoration: BoxDecoration(
          color: isToday ? AppColors.primary.withOpacity(0.1) : Colors.transparent,
          shape: BoxShape.circle,
          border: isToday ? Border.all(color: AppColors.primary, width: 2) : null,
        ),
        child: Center(
          child: Text(
            day.toString(),
            style: TextStyle(color: isToday ? AppColors.primary : Colors.grey, fontWeight: isToday ? FontWeight.bold : FontWeight.normal, fontSize: 14),
          ),
        ),
      );
    }

    double bubbleSize = 25.0;
    if (maxCalls > 0) {
      bubbleSize = ((calls / maxCalls) * 25) + 25;
      bubbleSize = bubbleSize.clamp(25.0, 50.0);
    }

    Color bubbleColor = AppColors.accent;
    if (isToday) bubbleColor = AppColors.primary;

    return GestureDetector(
      onTap: () => _onDateSelected(date),
      child: Container(
        width: bubbleSize,
        height: bubbleSize,
        decoration: BoxDecoration(
          color: bubbleColor,
          shape: BoxShape.circle,
          border: isToday ? Border.all(color: AppColors.primaryDark, width: 2) : null,
          boxShadow: [BoxShadow(color: bubbleColor.withOpacity(0.4), blurRadius: 4, offset: const Offset(0, 2))],
        ),
        child: Center(
          child: Text(
            day.toString(),
            style: TextStyle(color: Colors.white, fontWeight: isToday ? FontWeight.bold : FontWeight.w600, fontSize: 14),
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyBarChartContent(List<CallDataPoint> weekData) {
    if (weekData.isEmpty) {
      return _buildEmptyChart('No call data available', Icons.bar_chart);
    }

    final maxCalls = weekData.fold<int>(0, (max, item) => item.calls > max ? item.calls : max);
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: weekData.map((dataPoint) {
          final barHeight = maxCalls > 0 ? (dataPoint.calls / maxCalls) * 60.0 : 0.0;
          final isFuture = dataPoint.date.isAfter(normalizedToday);
          final isToday = _isSameDay(dataPoint.date, normalizedToday);
          
          return Expanded(
            child: GestureDetector(
              onTap: dataPoint.calls > 0 && !isFuture ? () => _onDateSelected(dataPoint.date) : null,
              child: Container(
                color: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      dataPoint.calls.toString(), 
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: isToday ? const Color(0xFFE65100) : isFuture ? Colors.grey : AppColors.textSecondary)
                    ),
                    const SizedBox(height: 4),
                    Flexible(
                      child: AnimatedBuilder(
                        animation: _barAnimationController,
                        builder: (context, child) {
                          final animatedHeight = barHeight * CurvedAnimation(parent: _barAnimationController, curve: Curves.easeOutCubic).value;
                          return Container(
                            width: 16.0,
                            height: animatedHeight.clamp(2.0, 60.0),
                            decoration: BoxDecoration(
                              gradient: isToday 
                                  ? const LinearGradient(colors: [Color(0xFFFFB74D), Color(0xFFFF9800)], begin: Alignment.bottomCenter, end: Alignment.topCenter)
                                  : isFuture
                                    ? LinearGradient(colors: [Colors.grey, Colors.grey], begin: Alignment.bottomCenter, end: Alignment.topCenter)
                                    : const LinearGradient(colors: [AppColors.accent, AppColors.primary], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                              borderRadius: const BorderRadius.all(Radius.circular(3)),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dataPoint.label, 
                      style: TextStyle(fontSize: 9, fontWeight: isToday ? FontWeight.bold : FontWeight.normal, color: isToday ? const Color(0xFFE65100) : isFuture ? Colors.grey : AppColors.textSecondary)
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCallGraphHeader() {
    return _buildCallActivityViewSelector();
  }

  void _navigatePrevious() {
    if (isWeeklyView) {
      _weeklyPageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    } else {
      _monthlyPageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  void _navigateNext() {
    if (isWeeklyView) {
      if(_currentWeekIndex >= 1000) return;
      _weeklyPageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
    else {
      if(_currentMonthIndex >= 1000) return;
      _monthlyPageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  Future<void> _onDateSelected(DateTime selectedDate) async {
    final normalizedSelectedDate = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    
    debugPrint('🎯 Dashboard date selected: $normalizedSelectedDate');
    
    setState(() {
      _selectedDate = normalizedSelectedDate;
      _showCallDetails = true;
      _selectedDateCalls = [];
      _isLoadingCallDetails = true;
    });

    await _loadCallDetailsForDate(normalizedSelectedDate);
    
    if (_showCallDetails) {
      _detailsAnimationController.forward();
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
        }
      });
    }
  }

  Future<void> _loadCallDetailsForDate(DateTime date) async {
    try {
      final dataService = Provider.of<DataService>(context, listen: false);

      debugPrint('📞 Loading call details for dashboard date: $date');

      final callDetails = await dataService.getCallDetailsForDate(
        date,
        forceRefresh: false,
      );
      
      debugPrint('✅ Dashboard call details loaded: ${callDetails.length} calls');
      
      if (mounted) {
        final callItems = callDetails.map((call) => CallItem.fromMap(call)).toList();
        
        final filteredCalls = callItems.where((call) {
          if (call.callDate == null) return false;
          final callDateNormalized = DateTime(call.callDate!.year, call.callDate!.month, call.callDate!.day);
          final selectedDateNormalized = DateTime(date.year, date.month, date.day);
          return callDateNormalized.isAtSameMomentAs(selectedDateNormalized);
        }).toList();
        
        debugPrint('📞 Final filtered calls for dashboard: ${filteredCalls.length}');
        
        setState(() {
          _selectedDateCalls = filteredCalls;
          _isLoadingCallDetails = false;
        });
        
        if (filteredCalls.isNotEmpty && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white, size: 18),
                  const SizedBox(width: 10),
                  Text(
                    '${filteredCalls.length} call${filteredCalls.length > 1 ? 's' : ''} found for ${_formatDetailDate(date)}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error loading call details for dashboard: $e');
      if (mounted) {
        setState(() {
          _selectedDateCalls = [];
          _isLoadingCallDetails = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Failed to load call details: ${e.toString()}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _closeCallDetails() {
    _detailsAnimationController.reverse();
    setState(() {
      _showCallDetails = false;
      _selectedDate = null;
      _selectedDateCalls = [];
      _isLoadingCallDetails = false;
    });
  }

  /// FIXED: Enhanced dashboard refresh using the correct DataService methods
  Future<void> _refreshDashboard() async {
    if (isRefreshing) return;
    
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => isRefreshing = true);
      
      try {
        await _checkConnectivity();
        
        if (_isOnline) {
          final dataService = Provider.of<DataService>(context, listen: false);
          
          debugPrint('🔄 Enhanced dashboard refresh using updated DataService...');
          
          // FIXED: Use the correct method name from DataService
          await dataService.refreshDashboard(force: true);
          
          // Reload dashboard data
          await Future.wait([
            _loadUserData(), 
            _loadFollowupData(), 
            _loadCallData()
          ]);
          
          if (_showCallDetails && _selectedDate != null) {
            await _loadCallDetailsForDate(_selectedDate!);
          }
          
          debugPrint('✅ Enhanced dashboard refresh completed successfully');
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Row(
                  children: [
                    Icon(Icons.refresh, color: Colors.white, size: 18),
                    SizedBox(width: 10),
                    Text('Dashboard refreshed successfully', style: TextStyle(fontSize: 13)),
                  ],
                ),
                backgroundColor: AppColors.success,
                behavior: SnackBarBehavior.floating,
                margin: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                duration: const Duration(seconds: 1),
              ),
            );
          }
        } else {
          debugPrint('⚠️  Skipping refresh - device is offline');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Row(
                  children: [
                    Icon(Icons.wifi_off, color: Colors.white, size: 18),
                    SizedBox(width: 10),
                    Text('No internet connection', style: TextStyle(fontSize: 13)),
                  ],
                ),
                backgroundColor: AppColors.warning,
                behavior: SnackBarBehavior.floating,
                margin: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        }
      } catch (e) {
        debugPrint('❌ Enhanced dashboard refresh failed: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.error, color: Colors.white, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Refresh failed: ${e.toString()}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => isRefreshing = false);
        }
      }
    });
  }

  Widget _buildCallActivityBarGraph() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1.5),
        boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Column(
        children: [
          _buildCallGraphHeader(),
          const SizedBox(height: 16),
          _buildCallGraphWithErrorHandling(),
        ],
      ),
    );
  }

  Widget _buildCallGraphWithErrorHandling() {
    if (errorMessage != null) return _buildErrorState();
    if (isLoadingCalls) return _buildLoadingChart();
    return _buildWithErrorBoundary(isWeeklyView ? _buildSwipeableWeeklyBarChart() : _buildSwipeableMonthlyBubbleChart());
  }

  Widget _buildEmptyChart(String message, IconData icon) {
    return SizedBox(
      height: 110,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: Colors.grey),
            const SizedBox(height: 8),
            Text(message, style: TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingChart() {
    return SizedBox(
      height: 110,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.primary),
            const SizedBox(height: 12),
            Text('Loading chart data...', style: TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return SizedBox(
      height: 110,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 32, color: AppColors.error),
            const SizedBox(height: 8),
            Text(errorMessage ?? 'Could not load chart', style: const TextStyle(color: AppColors.error, fontSize: 12), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _refreshDashboard,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallDetailsSection() {
    if (!_showCallDetails || _selectedDate == null) return const SizedBox.shrink();
    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, 1), end: const Offset(0, 0)).animate(_detailsSlideAnimation),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder, width: 1.5),
          boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildEnhancedCallDetailsHeader(),
            if (_isLoadingCallDetails) _buildLoadingState()
            else if (_selectedDateCalls.isEmpty) _buildEmptyCallState()
            else _buildEnhancedCallList(),
          ],
        ),
      ),
    );
  }

  Widget _buildEnhancedCallDetailsHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
        borderRadius: BorderRadius.only(topLeft: Radius.circular(16), topRight: Radius.circular(16)),
      ),
      child: Row(
        children: [
          const Icon(Icons.phone, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Call Details', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                Text(_formatDetailDate(_selectedDate!), style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13)),
              ],
            ),
          ),
          if (!_isLoadingCallDetails && _selectedDateCalls.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: () => _navigateToFilteredCallList(_selectedDate!),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withOpacity(0.2),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.list, color: Colors.white, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      'View All ${_selectedDateCalls.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (!_isLoadingCallDetails)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
              child: Text('${_selectedDateCalls.length} calls', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
            ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _closeCallDetails,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
              child: const Icon(Icons.close, color: Colors.white, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToFilteredCallList(DateTime selectedDate) {
    final dataService = Provider.of<DataService>(context, listen: false);
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CallListPage(
          dataService: dataService,
          initialFromDate: selectedDate,
          initialToDate: selectedDate,
          filterTitle: 'Calls for ${_formatDetailDate(selectedDate)}',
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.all(32),
      child: const Center(
        child: Column(
          children: [
            CircularProgressIndicator(color: AppColors.primary),
            SizedBox(height: 12),
            Text('Loading call details...', style: TextStyle(color: AppColors.textSecondary, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyCallState() {
    return Container(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.phone_disabled, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text('No calls found for this date', style: TextStyle(color: Colors.grey, fontSize: 16, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildEnhancedCallList() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _selectedDateCalls.take(3).length,
              separatorBuilder: (context, index) => Divider(color: Colors.grey.withOpacity(0.3), height: 1),
              itemBuilder: (context, index) {
                final call = _selectedDateCalls[index];
                return _buildEnhancedCallItem(call);
              },
            ),
          ),
          
          if (_selectedDateCalls.length > 3)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
              ),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () => _navigateToFilteredCallList(_selectedDate!),
                  icon: const Icon(Icons.list, size: 18, color: AppColors.primary),
                  label: Text(
                    'View All ${_selectedDateCalls.length} Calls',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEnhancedCallItem(CallItem call) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.call, color: AppColors.primary, size: 16),
          ),
          const SizedBox(width: 12),
          
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  call.clientName, 
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary), 
                  maxLines: 1, 
                  overflow: TextOverflow.ellipsis
                ),
                if (call.contactName.isNotEmpty && call.contactName != 'N/A') ...[
                  const SizedBox(height: 2),
                  Text(
                    call.contactName,
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (call.contactNo.isNotEmpty && call.contactNo != 'N/A') ...[
                      Icon(Icons.phone, size: 12, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        call.contactNo,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Icon(Icons.access_time, size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      call.callDate != null ? _formatCallDate(call.callDate!) : 'No date',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatCallDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final day = date.day.toString().padLeft(2, '0');
    final month = months[date.month - 1];
    final year = date.year;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day $month $year, $hour:$minute';
  }

  String _formatDetailDate(DateTime date) {
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${days[date.weekday % 7]}, ${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Widget _buildNavButton(IconData icon, VoidCallback? onPressed) {
    final bool isEnabled = onPressed != null;
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: const Color(0xFFF5F5F5), shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE0E0E0))),
        child: Icon(icon, size: 18, color: isEnabled ? AppColors.textSecondary : Colors.grey),
      ),
    );
  }

  String _formatWeekPeriod(DateTime weekStart) {
    final endDate = weekStart.add(const Duration(days: 6));
    return '${_formatDate(weekStart)} - ${_formatDate(endDate)}';
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}';
  }

  String _formatMonth(DateTime date) {
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    return '${months[date.month - 1]} ${date.year}';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    final normalizedA = DateTime(a.year, a.month, a.day);
    final normalizedB = DateTime(b.year, b.month, b.day);
    return normalizedA.isAtSameMomentAs(normalizedB);
  }

  void _logout(BuildContext context) {
    final dataService = Provider.of<DataService>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.logout, color: AppColors.error, size: 24),
            const SizedBox(width: 12),
            const Text('Logout', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text('Are you sure you want to logout?', style: TextStyle(color: AppColors.textPrimary, fontSize: 16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary))
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              
              // Use the enhanced DataService clearAllData method
              await dataService.clearAllData();
              
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  void _navigateTo(BuildContext context, String routeName) {
    Navigator.pop(context);
    Navigator.pushNamed(context, routeName);
  }

  /// Enhanced dashboard statistics section
  Widget _buildDashboardStatsSection() {
    if (followupData.isEmpty && callData.isEmpty) return const SizedBox.shrink();
    
    final analysis = SmartReminderSystem.analyzeReminders(followupData);
    final todayCallCount = callData.where((call) => call.isToday).fold<int>(0, (sum, call) => sum + call.calls);
    final weeklyCallTotal = callData.fold<int>(0, (sum, call) => sum + call.calls);
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder, width: 1.5),
        boxShadow: [BoxShadow(color: AppColors.accent.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Stats',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Today\'s Calls',
                  todayCallCount.toString(),
                  Icons.phone_in_talk,
                  AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Weekly Total',
                  weeklyCallTotal.toString(),
                  Icons.trending_up,
                  AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Urgent Tasks',
                  analysis.urgentCount.toString(),
                  Icons.priority_high,
                  analysis.hasUrgentItems ? AppColors.error : AppColors.success,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Total Tasks',
                  analysis.totalActiveItems.toString(),
                  Icons.assignment,
                  AppColors.warning,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    int crossAxisCount = _getCrossAxisCount(width);
    double iconSize = width * 0.1;

    final items = [
      ['Call List', '/callList', FontAwesomeIcons.phone, AppColors.primary],
      ['Call Entry', '/callEntry', FontAwesomeIcons.phoneVolume, AppColors.success],
      ['Client List', '/clientList', FontAwesomeIcons.users, AppColors.warning],
      ['Client Create', '/clientCreate', FontAwesomeIcons.userPlus, const Color(0xFF651FFF)],
      ['Outstandings', '/outstandings', FontAwesomeIcons.wallet, const Color(0xFF00B8D4)],
      ['Follow-up', '/followupList', FontAwesomeIcons.solidFlag, AppColors.error],
    ];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryDark,
        elevation: 4.0,
        titleSpacing: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Row(
          children: [
            Image.asset(
              'assets/logo.png',
              width: 40,
              height: 40,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.image_not_supported, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 12),
            const Text(
              'FRESA SALES', 
              style: TextStyle(
                color: Colors.white, 
                fontWeight: FontWeight.bold, 
                fontSize: 20
              )
            ),
          ],
        ),
        actions: [
          if (!_isOnline)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off, color: Colors.white, size: 16),
            ),
          
          if (isRefreshing)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(8),
              child: const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            ),
          
          IconButton(
            onPressed: () => _logout(context),
            icon: const Icon(
              Icons.logout,
              color: Colors.white,
              size: 24,
            ),
            tooltip: 'Logout',
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: RefreshIndicator(
        onRefresh: _refreshDashboard,
        color: AppColors.primary,
        backgroundColor: Colors.white,
        displacement: 40.0,
        strokeWidth: 2.0,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Welcome, $salesPersonName", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                              const SizedBox(height: 4),
                              Text("$companyName • $branchName", style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              // Enhanced reminder app bar with better text readability
              _buildModernReminderAppBar(),
              const SizedBox(height: 20),
              _buildQuickActionsSection(width, crossAxisCount, iconSize, items),
              
              // Optional: Add dashboard stats section
              if (hasDataLoaded && (followupData.isNotEmpty || callData.isNotEmpty))
                _buildDashboardStatsSection(),
              
              const SizedBox(height: 25),
              if (!hasDataLoaded)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0), 
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 16),
                        Text('Loading dashboard...', style: TextStyle(color: AppColors.textSecondary)),
                      ],
                    )
                  )
                )
              else ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text("Call Analytics", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                ),
                const SizedBox(height: 15),
                _buildCallActivityBarGraph(),
                _buildCallDetailsSection(),
                const SizedBox(height: 30),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        color: Colors.white,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.copyright_rounded, color: Colors.grey, size: 14),
            const SizedBox(width: 8),
            Text(
              "Powered by Fresa Technologies", 
              style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w500)
            ),
          ],
        ),
      ),
    );
  }
}
