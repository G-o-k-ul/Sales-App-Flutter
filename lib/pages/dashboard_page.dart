import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../services/data_service.dart';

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
  
  // Pastel Sky Blue for consistent drawer and dialog backgrounds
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
    return CallDataPoint(
      date: _parseDateTime(validatedMap['date']?.toString()) ?? DateTime.now(),
      calls: validatedMap['calls'] as int? ?? 0,
      label: validatedMap['day']?.toString() ?? '',
      isToday: validatedMap['isToday'] as bool? ?? false,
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
      return DateTime.parse(dateValue);
    } catch (e) {
      debugPrint('Error parsing date: $dateValue - $e');
      return DateTime.now();
    }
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
      clientName: map['client_name']?.toString() ?? 'Unknown Client',
      contactName: map['contact_name']?.toString() ?? '',
      contactNo: map['contact_no']?.toString() ?? '',
      callDate: _parseDate(map['call_date']),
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

class FollowupItem {
  final String id;
  final String clientName;
  final DateTime date;
  final String activity;
  final String priority;
  final String status;

  const FollowupItem({
    required this.id,
    required this.clientName,
    required this.date,
    required this.activity,
    required this.priority,
    required this.status,
  });

  factory FollowupItem.fromMap(Map<String, dynamic> map) {
    return FollowupItem(
      id: map['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      clientName: map['clientName']?.toString() ?? map['Client']?.toString() ?? 'Unknown',
      date: _parseDateSafely(map['date']?.toString() ?? map['followup date']?.toString()),
      activity: map['activity']?.toString() ?? map['followup activity']?.toString() ?? '',
      priority: map['priority']?.toString() ?? map['Priority']?.toString() ?? 'medium',
      status: map['status']?.toString() ?? 'pending',
    );
  }

  static DateTime _parseDateSafely(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty || dateStr == 'null') {
      return DateTime.now();
    }

    try {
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

  bool get isOverdue {
    final today = DateTime.now();
    final dateOnly = DateTime(date.year, date.month, date.day);
    final todayOnly = DateTime(today.year, today.month, today.day);
    return dateOnly.isBefore(todayOnly) && status.toLowerCase() != 'completed';
  }

  bool get isToday {
    final today = DateTime.now();
    return date.year == today.year && 
           date.month == today.month && 
           date.day == today.day;
  }

  bool get isUpcoming {
    final today = DateTime.now();
    final weekFromNow = today.add(const Duration(days: 7));
    return date.isAfter(today) && date.isBefore(weekFromNow);
  }
}

enum UrgencyLevel { none, low, medium, high, critical }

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
}

class SmartReminderSystem {
  static ReminderAnalysis analyzeReminders(List<FollowupItem> followups) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    final overdue = followups.where((f) => f.isOverdue).toList();
    final todayItems = followups.where((f) => f.isToday).toList();
    final upcoming = followups.where((f) => f.isUpcoming).toList();
    
    final criticalItems = overdue.where((f) => 
      f.priority.toLowerCase() == 'high' || 
      f.date.difference(today).inDays.abs() > 3
    ).toList();
    
    final urgencyLevel = _calculateUrgencyLevel(overdue, todayItems, criticalItems);
    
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
  ) {
    if (critical.isNotEmpty) return UrgencyLevel.critical;
    if (overdue.length >= 5) return UrgencyLevel.high;
    if (overdue.isNotEmpty || today.length >= 3) return UrgencyLevel.medium;
    if (today.isNotEmpty) return UrgencyLevel.low;
    return UrgencyLevel.none;
  }

  static String generateReminderMessage(ReminderAnalysis analysis) {
    switch (analysis.urgencyLevel) {
      case UrgencyLevel.critical:
        return '🚨 ${analysis.critical.length} critical follow-ups need immediate attention!';
      case UrgencyLevel.high:
        return '⚠️ ${analysis.overdue.length} overdue follow-ups require action';
      case UrgencyLevel.medium:
        if (analysis.overdue.isNotEmpty) {
          return '📋 ${analysis.overdue.length} overdue, ${analysis.today.length} due today';
        }
        return '📅 ${analysis.today.length} follow-ups scheduled for today';
      case UrgencyLevel.low:
        return '✅ ${analysis.today.length} task${analysis.today.length > 1 ? 's' : ''} for today';
      case UrgencyLevel.none:
        return '🎉 All caught up! No urgent tasks.';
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

  // User data
  String salesPersonName = '';
  String companyName = '';
  String branchName = '';
  
  // Followup data
  List<FollowupItem> followupData = [];
  bool isLoadingFollowups = true;
  
  // Call data
  List<CallDataPoint> callData = [];
  Map<DateTime, int> dailyCallData = {};
  bool isLoadingCalls = true;
  
  // State management
  bool hasDataLoaded = false;
  bool isRefreshing = false;
  String? errorMessage;
  
  // Connectivity
  bool _isOnline = true;
  late StreamSubscription<ConnectivityResult> _connectivitySubscription;
  
  // View state
  bool isWeeklyView = true;
  DateTime currentWeekStart = _getCurrentWeekStart();
  DateTime currentMonth = DateTime.now();
  
  // Controllers
  late ScrollController _scrollController;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late AnimationController _barAnimationController;
  late PageController _weeklyPageController;
  late PageController _monthlyPageController;
  
  // Calendar
  late CalendarFormat _calendarFormat;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  // Call details for selected date
  DateTime? _selectedDate;
  List<CallItem> _selectedDateCalls = [];
  bool _showCallDetails = false;
  bool _isLoadingCallDetails = false;
  late AnimationController _detailsAnimationController;
  late Animation<double> _detailsSlideAnimation;

  // Debouncing
  Timer? _refreshDebounce;

  // Chart data for PageView
  Map<int, List<CallDataPoint>> _weeklyChartData = {};
  Map<int, Map<DateTime, int>> _monthlyChartData = {};
  int _currentWeekIndex = 1000; // Start in middle for infinite scrolling
  int _currentMonthIndex = 1000; // Start in middle for infinite scrolling

  static DateTime _getCurrentWeekStart() {
    final now = DateTime.now();
    final weekday = now.weekday % 7;
    return now.subtract(Duration(days: weekday));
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
    _calendarFormat = CalendarFormat.month;
    _selectedDay = DateTime.now();
  }

  void _initializeAnimations() {
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true);

    _barAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _barAnimationController.forward();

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
        } catch (e) {
          debugPrint('Error in widget: $e');
          return _buildErrorWidget('An unexpected error occurred');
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

  Future<void> _loadFollowupData() async {
    if (!mounted) return;
    
    setState(() {
      isLoadingFollowups = true;
      errorMessage = null;
    });
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      const fromDate = '01-SEP-25';
      const toDate = '31-OCT-25';

      debugPrint('=== DASHBOARD FOLLOWUP LOAD ===');
      debugPrint('From Date: $fromDate');
      debugPrint('To Date: $toDate');
      
      final followups = await dataService.getFollowups(
        fromDate: fromDate,
        toDate: toDate,
      );

      debugPrint('Dashboard followups received: ${followups.length}');
      
      if (mounted) {
        final followupItems = followups.map((item) => FollowupItem.fromMap(item)).toList();
        
        debugPrint('Dashboard mapped followup items: ${followupItems.length}');
        
        setState(() {
          followupData = followupItems;
          isLoadingFollowups = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading followup data for dashboard: $e');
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
      final results = await Future.wait([
        dataService.getWeeklyCallData(currentWeekStart),
        dataService.getDailyCallData(currentMonth),
      ]);
      
      if (mounted) {
        setState(() {
          callData = (results[0] as List<Map<String, dynamic>>)
              .map((e) => CallDataPoint.fromMap(e)).toList();
          dailyCallData = results[1] as Map<DateTime, int>;
          
          // Cache the data for PageView
          _weeklyChartData[_currentWeekIndex] = callData;
          _monthlyChartData[_currentMonthIndex] = dailyCallData;
          
          isLoadingCalls = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading call data: $e');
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

  // Load data for specific week index
  Future<void> _loadWeeklyDataForIndex(int index) async {
    if (_weeklyChartData.containsKey(index)) return;
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final weekOffset = index - _currentWeekIndex;
      final weekStart = currentWeekStart.add(Duration(days: weekOffset * 7));
      
      // Prevent future weeks
      if (weekStart.isAfter(_getCurrentWeekStart())) return;
      
      final weeklyData = await dataService.getWeeklyCallData(weekStart);
      
      if (mounted) {
        setState(() {
          _weeklyChartData[index] = weeklyData.map((e) => CallDataPoint.fromMap(e)).toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading weekly data for index $index: $e');
    }
  }

  // Load data for specific month index
  Future<void> _loadMonthlyDataForIndex(int index) async {
    if (_monthlyChartData.containsKey(index)) return;
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final monthOffset = index - _currentMonthIndex;
      final monthStart = DateTime(currentMonth.year, currentMonth.month + monthOffset, 1);
      
      // Prevent future months
      final currentMonthStart = DateTime(DateTime.now().year, DateTime.now().month, 1);
      if (monthStart.isAfter(currentMonthStart)) return;
      
      final monthlyData = await dataService.getDailyCallData(monthStart);
      
      if (mounted) {
        setState(() {
          _monthlyChartData[index] = monthlyData;
        });
      }
    } catch (e) {
      debugPrint('Error loading monthly data for index $index: $e');
    }
  }

  // Updated Profile Dialog with all information
  void _showProfileDialog() {
    final dataService = Provider.of<DataService>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.dialogBackground, // Pastel sky blue background
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: EdgeInsets.zero,
        contentPadding: const EdgeInsets.all(20),
        title: Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
            ),
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          child: const Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.white,
                radius: 20,
                child: Icon(Icons.person, color: AppColors.primary, size: 24),
              ),
              SizedBox(width: 12),
              Text(
                'Profile Information',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        content: Container(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildCompactProfileItem(
                  'Sales Person',
                  dataService.salesPersonName ?? 'N/A',
                  Icons.person_outline,
                  AppColors.success,
                ),
                _buildCompactProfileItem(
                  'Company Name',
                  dataService.companyName ?? 'N/A',
                  Icons.business_outlined,
                  AppColors.primary,
                ),
                _buildCompactProfileItem(
                  'Company Reference',
                  dataService.companyRefId ?? 'N/A',
                  Icons.tag_outlined,
                  const Color(0xFF9C27B0),
                ),
                _buildCompactProfileItem(
                  'Branch',
                  dataService.branchName ?? 'N/A',
                  Icons.location_on_outlined,
                  AppColors.warning,
                ),
                _buildCompactProfileItem(
                  'User ID',
                  dataService.userId ?? 'N/A',
                  Icons.badge_outlined,
                  const Color(0xFFE91E63),
                ),
                _buildCompactProfileItem(
                  'User Name',
                  dataService.userName ?? 'N/A',
                  Icons.email_outlined,
                  const Color(0xFF00BCD4),
                ),
                _buildCompactProfileItem(
                  'Employee Reference',
                  dataService.employeeRefId ?? 'N/A',
                  Icons.work_outline,
                  const Color(0xFF607D8B),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Close',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Updated Profile Item with color differentiation
  Widget _buildCompactProfileItem(String label, String value, IconData icon, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2), width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon, 
              color: color, 
              size: 20
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: color.withOpacity(0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Updated Drawer with pastel sky blue background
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
      backgroundColor: AppColors.drawerBackground, // Pastel sky blue background
      child: ListView(
        padding: EdgeInsets.zero,
        children: <Widget>[
          UserAccountsDrawerHeader(
            accountName: Text(
              salesPersonName, 
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)
            ),
            accountEmail: Text('$companyName • $branchName'),
            currentAccountPicture: const CircleAvatar(
              backgroundColor: Colors.white, 
              child: Icon(Icons.person, size: 40, color: AppColors.primaryDark)
            ),
            decoration: const BoxDecoration(color: AppColors.primary),
          ),
          
          // Navigation Items
          ...items.map((item) => ListTile(
            leading: Icon(
              item[2] as IconData, 
              color: AppColors.primaryDark, 
              size: 20
            ),
            title: Text(
              item[0] as String,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            onTap: () => _navigateTo(context, item[1] as String),
          )),
          
          const Divider(color: AppColors.cardBorder),
          
          // Profile (Direct menu item)
          ListTile(
            leading: const Icon(Icons.person_outline, color: AppColors.primaryDark, size: 20),
            title: const Text('Profile', style: TextStyle(color: AppColors.textPrimary)),
            onTap: () {
              Navigator.pop(context);
              _showProfileDialog();
            },
          ),
          
          const Divider(color: AppColors.cardBorder),
          
          // Logout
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

  Widget buildDashboardItem(
    BuildContext context, 
    String label, 
    String route, 
    IconData iconData, 
    Color color, 
    double iconSize
  ) {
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
                Icon(
                  iconData, 
                  size: iconSize * 0.8,
                  color: color,
                ),
                SizedBox(height: iconSize * 0.15),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.1,
                  ),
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

  Widget _buildModernReminderAppBar() {
    debugPrint('=== REMINDER BAR DEBUG ===');
    debugPrint('isLoadingFollowups: $isLoadingFollowups');
    debugPrint('followupData.length: ${followupData.length}');
    
    if (isLoadingFollowups && followupData.isEmpty) {
      debugPrint('Showing loading state');
      return _buildLoadingReminderBar();
    }

    final analysis = SmartReminderSystem.analyzeReminders(followupData);
    
    debugPrint('Analysis - hasAnyItems: ${analysis.hasAnyItems}');
    debugPrint('Analysis - totalActiveItems: ${analysis.totalActiveItems}');
    debugPrint('=========================');

    if (!analysis.hasAnyItems) {
      return _buildAllClearReminderBar();
    }

    return _buildWithErrorBoundary(_buildActiveReminderBar(analysis));
  }

  Widget _buildActiveReminderBar(ReminderAnalysis analysis) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: analysis.hasUrgentItems 
            ? [const Color(0xFFFFF3E0), const Color(0xFFFFE0B2)] 
            : [AppColors.surface, const Color(0xFFBBDEFB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (analysis.hasUrgentItems 
            ? const Color(0xFFFFB74D) 
            : AppColors.accent
          ).withOpacity(0.3), 
          width: 1.5
        ),
        boxShadow: [
          BoxShadow(
            color: (analysis.hasUrgentItems 
              ? AppColors.warning 
              : AppColors.primary
            ).withOpacity(0.1), 
            blurRadius: 15, 
            offset: const Offset(0, 5)
          )
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ScaleTransition(
                  scale: analysis.hasUrgentItems 
                    ? _pulseAnimation 
                    : const AlwaysStoppedAnimation(1.0),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: analysis.hasUrgentItems 
                          ? [const Color(0xFFEF5350), AppColors.warning] 
                          : [AppColors.secondary, AppColors.primary]
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: (analysis.hasUrgentItems 
                            ? AppColors.error 
                            : AppColors.primary
                          ).withOpacity(0.4), 
                          blurRadius: 12, 
                          offset: const Offset(0, 4)
                        )
                      ],
                    ),
                    child: Icon(
                      analysis.hasUrgentItems 
                        ? Icons.notifications_active_rounded 
                        : Icons.schedule_rounded, 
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
                        analysis.hasUrgentItems 
                          ? '🚨 Urgent Reminders' 
                          : '📅 Upcoming Tasks',
                        style: TextStyle(
                          fontSize: 16, 
                          fontWeight: FontWeight.w800, 
                          color: analysis.hasUrgentItems 
                            ? const Color(0xFFBF360C) 
                            : AppColors.primaryDark
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        SmartReminderSystem.generateReminderMessage(analysis), 
                        style: const TextStyle(
                          fontSize: 13, 
                          color: AppColors.textSecondary
                        )
                      ),
                    ],
                  ),
                ),
                _buildReminderActionButton(
                  Icons.visibility_rounded, 
                  analysis.hasUrgentItems 
                    ? AppColors.error 
                    : AppColors.primary, 
                  () => Navigator.pushNamed(context, '/followupList')
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingReminderBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF3E5F5), Color(0xFFE1BEE7)]
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF9C27B0).withOpacity(0.3), 
          width: 1.5
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFAB47BC), Color(0xFF9C27B0)]
              ),
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            child: const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '⏳ Loading Reminders', 
                  style: TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.w800, 
                    color: Color(0xFF4A148C)
                  )
                ),
                SizedBox(height: 4),
                Text(
                  'Checking for pending follow-ups...', 
                  style: TextStyle(
                    fontSize: 13, 
                    color: Color(0xFF6A1B9A), 
                    fontWeight: FontWeight.w500
                  )
                ),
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
        gradient: const LinearGradient(
          colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)]
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.success.withOpacity(0.3), 
          width: 1.5
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.success.withOpacity(0.1), 
            blurRadius: 15, 
            offset: const Offset(0, 5)
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF66BB6A), AppColors.success]
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.success.withOpacity(0.4), 
                  blurRadius: 8, 
                  offset: const Offset(0, 3)
                )
              ],
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded, 
              color: Colors.white, 
              size: 24
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '✨ All Clear!', 
                  style: TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.w800, 
                    color: Color(0xFF2E7D32)
                  )
                ),
                SizedBox(height: 4),
                Text(
                  'No urgent follow-ups today.', 
                  style: TextStyle(
                    fontSize: 13, 
                    color: Color(0xFF388E3C), 
                    fontWeight: FontWeight.w500
                  )
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/followupList'),
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFA5D6A7), 
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)
              )
            ),
            child: const Text(
              'View All', 
              style: TextStyle(
                color: Color(0xFF2E7D32), 
                fontWeight: FontWeight.w600
              )
            ),
          ),
        ],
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
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4), 
              blurRadius: 8, 
              offset: const Offset(0, 3)
            )
          ],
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
          child: Text(
            "Quick Actions",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 15),
        
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.cardBorder,
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.accent.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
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
              return buildDashboardItem(
                context,
                items[index][0] as String,
                items[index][1] as String,
                items[index][2] as IconData,
                items[index][3] as Color,
                iconSize,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCallActivityViewSelector() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _setViewMode(false), // Week view
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                decoration: BoxDecoration(
                  color: !isWeeklyView ? Colors.white : Colors.transparent,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(7),
                    bottomLeft: Radius.circular(7),
                  ),
                  border: !isWeeklyView ? Border.all(color: AppColors.primary, width: 1.5) : null,
                ),
                child: Text(
                  'Week',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: !isWeeklyView ? FontWeight.bold : FontWeight.normal,
                    color: !isWeeklyView ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _setViewMode(true), // Month view
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                decoration: BoxDecoration(
                  color: isWeeklyView ? Colors.white : Colors.transparent,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(7),
                    bottomRight: Radius.circular(7),
                  ),
                  border: isWeeklyView ? Border.all(color: AppColors.primary, width: 1.5) : null,
                ),
                child: Text(
                  'Month',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isWeeklyView ? FontWeight.bold : FontWeight.normal,
                    color: isWeeklyView ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _setViewMode(bool isMonthly) {
    if (isMonthly != isWeeklyView) return; // Already in the correct mode
    
    _closeCallDetails();
    setState(() {
      isWeeklyView = !isMonthly;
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
          if (mounted) {
            setState(() {
              _currentMonthIndex = index;
              final monthOffset = index - 1000;
              currentMonth = DateTime(DateTime.now().year, DateTime.now().month + monthOffset, 1);
            });
            
            _loadMonthlyDataForIndex(index - 1);
            _loadMonthlyDataForIndex(index + 1);
          }
        },
        itemBuilder: (context, index) {
          final monthOffset = index - 1000;
          final targetMonth = DateTime(DateTime.now().year, DateTime.now().month + monthOffset, 1);
          
          final currentMonthStart = DateTime(DateTime.now().year, DateTime.now().month, 1);
          if (targetMonth.isAfter(currentMonthStart)) {
            return Container();
          }
          
          return FutureBuilder(
            future: _ensureMonthlyDataLoaded(index),
            builder: (context, snapshot) {
              final monthData = _monthlyChartData[index] ?? {};
              return _buildMonthlyBubbleChartContent(targetMonth, monthData);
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
          if (mounted) {
            setState(() {
              _currentWeekIndex = index;
              final weekOffset = index - 1000;
              currentWeekStart = _getCurrentWeekStart().add(Duration(days: weekOffset * 7));
            });
            
            _loadWeeklyDataForIndex(index - 1);
            _loadWeeklyDataForIndex(index + 1);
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
              return Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F8E9), 
                      borderRadius: BorderRadius.circular(8)
                    ),
                    child: Text(
                      _formatWeekPeriod(targetWeekStart),
                      textAlign: TextAlign.center, 
                      style: const TextStyle(
                        fontSize: 12, 
                        fontWeight: FontWeight.w600, 
                        color: Color(0xFF558B2F)
                      )
                    ),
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

  Widget _buildMonthlyBubbleChartContent(DateTime targetMonth, Map<DateTime, int> monthData) {
    final now = DateTime.now();
    final daysInMonth = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
    final firstDayOfMonth = DateTime(targetMonth.year, targetMonth.month, 1);
    final startWeekday = firstDayOfMonth.weekday % 7;
    
    final maxCalls = monthData.values.fold<int>(0, (max, calls) => calls > max ? calls : max);
    final totalCalls = monthData.values.fold<int>(0, (sum, calls) => sum + calls);
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        children: [
          Text(
            _formatMonth(targetMonth),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${totalCalls.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')} Calls',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          
          Expanded(
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 1,
              ),
              itemCount: daysInMonth + startWeekday,
              itemBuilder: (context, index) {
                if (index < startWeekday) {
                  return const SizedBox.shrink();
                }
                
                final day = index - startWeekday + 1;
                final date = DateTime(targetMonth.year, targetMonth.month, day);
                final normalizedDate = DateTime(date.year, date.month, date.day);
                final calls = monthData[normalizedDate] ?? 0;
                final isToday = _isSameDay(date, now);
                
                return _buildImprovedBubbleDay(day, calls, maxCalls, isToday, date);
              },
            ),
          ),
          
          const SizedBox(height: 16),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Text('Sun', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Mon', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Tue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Wed', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Thu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Fri', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              Text('Sat', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImprovedBubbleDay(int day, int calls, int maxCalls, bool isToday, DateTime date) {
    if (calls == 0) {
      return Container(
        decoration: BoxDecoration(
          color: isToday ? Colors.grey[200] : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            day.toString(),
            style: TextStyle(
              color: isToday ? AppColors.primary : Colors.grey[500],
              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
              fontSize: 14,
            ),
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
    
    if (isToday) {
      bubbleColor = AppColors.primary;
    }

    return GestureDetector(
      onTap: () => _onDateSelected(date),
      child: Container(
        width: bubbleSize,
        height: bubbleSize,
        decoration: BoxDecoration(
          color: bubbleColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: bubbleColor.withOpacity(0.4),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                day.toString(),
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: isToday ? FontWeight.bold : FontWeight.w600,
                  fontSize: bubbleSize > 40 ? 12 : 10,
                ),
              ),
              if (bubbleSize > 35)
                Text(
                  calls.toString(),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: bubbleSize > 40 ? 10 : 8,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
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
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: weekData.map((dataPoint) {
          final barHeight = maxCalls > 0 ? (dataPoint.calls / maxCalls) * 60.0 : 0.0;
          
          return Expanded(
            child: GestureDetector(
              onTap: dataPoint.calls > 0 ? () => _onDateSelected(dataPoint.date) : null,
              child: Container(
                color: Colors.transparent,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      dataPoint.calls.toString(), 
                      style: TextStyle(
                        fontSize: 9, 
                        fontWeight: FontWeight.bold, 
                        color: dataPoint.isToday ? const Color(0xFFE65100) : AppColors.textSecondary
                      )
                    ),
                    const SizedBox(height: 4),
                    AnimatedBuilder(
                      animation: _barAnimationController,
                      builder: (context, child) {
                        final animatedHeight = barHeight * CurvedAnimation(
                          parent: _barAnimationController, 
                          curve: Curves.easeOutCubic
                        ).value;
                        return Container(
                          width: 16.0,
                          height: animatedHeight.clamp(2.0, 60.0),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: dataPoint.isToday 
                                  ? [const Color(0xFFFFB74D), AppColors.warning]
                                  : [AppColors.accent, AppColors.primary],
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                            ),
                            borderRadius: const BorderRadius.all(Radius.circular(3)),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      dataPoint.label, 
                      style: TextStyle(
                        fontSize: 9, 
                        fontWeight: dataPoint.isToday ? FontWeight.bold : FontWeight.normal, 
                        color: dataPoint.isToday ? const Color(0xFFE65100) : AppColors.textSecondary
                      )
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
    return Column(
      children: [
        Row(
          children: [
            _buildNavButton(
              Icons.chevron_left, 
              () => _navigatePrevious()
            ),
            Expanded(
              child: _buildCallActivityViewSelector(),
            ),
            _buildNavButton(
              Icons.chevron_right, 
              () => _navigateNext()
            ),
          ],
        ),
      ],
    );
  }

  void _navigatePrevious() {
    if (isWeeklyView) {
      _weeklyPageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _monthlyPageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _navigateNext() {
    if (isWeeklyView) {
      final currentWeek = _getCurrentWeekStart();
      final targetWeek = currentWeekStart.add(const Duration(days: 7));
      if (targetWeek.isAfter(currentWeek)) return;
      
      _weeklyPageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      final currentMonthStart = DateTime(DateTime.now().year, DateTime.now().month, 1);
      final targetMonth = DateTime(currentMonth.year, currentMonth.month + 1, 1);
      if (targetMonth.isAfter(currentMonthStart)) return;
      
      _monthlyPageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _onDateSelected(DateTime selectedDate) async {
    setState(() {
      _selectedDate = selectedDate;
      _showCallDetails = true;
      _selectedDateCalls = [];
      _isLoadingCallDetails = true;
    });

    await _loadCallDetailsForDate(selectedDate);
    
    if (_showCallDetails) {
      _detailsAnimationController.forward();
      Future.delayed(const Duration(milliseconds: 200), () {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent + 100,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        }
      });
    }
  }

  Future<void> _loadCallDetailsForDate(DateTime date) async {
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      final fromDate = date.toIso8601String();
      final toDate = date.add(const Duration(days: 1)).toIso8601String();
      
      final calls = await dataService.getCalls(
        fromDate: fromDate,
        toDate: toDate,
      );
      
      if (mounted) {
        final callItems = calls.map((call) => CallItem.fromMap(call)).toList();
        
        setState(() {
          _selectedDateCalls = callItems;
          _isLoadingCallDetails = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading call details: $e');
      if (mounted) {
        setState(() {
          _selectedDateCalls = [];
          _isLoadingCallDetails = false;
        });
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

  Future<void> _refreshDashboard() async {
    if (isRefreshing) return;
    
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => isRefreshing = true);
      
      try {
        await _checkConnectivity();
        
        if (_isOnline) {
          await Future.wait([
            _loadUserData(),
            _loadFollowupData(),
            _loadCallData(),
          ]);
          
          if (_showCallDetails && _selectedDate != null) {
            await _loadCallDetailsForDate(_selectedDate!);
          }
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
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.3),
            blurRadius: 15, 
            offset: const Offset(0, 5)
          )
        ],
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
    if (errorMessage != null) {
      return _buildErrorState();
    }
    
    if (isLoadingCalls) {
      return _buildLoadingChart();
    }
    
    return _buildWithErrorBoundary(
      isWeeklyView ? _buildSwipeableWeeklyBarChart() : _buildSwipeableMonthlyBubbleChart()
    );
  }

  Widget _buildEmptyChart(String message, IconData icon) {
    return SizedBox(
      height: 110,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: Colors.grey[400]),
            const SizedBox(height: 8),
            Text(
              message,
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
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
            Text(
              'Loading chart data...',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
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
            Text(
              errorMessage ?? 'Could not load chart',
              style: const TextStyle(color: AppColors.error, fontSize: 12),
              textAlign: TextAlign.center,
            ),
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
    if (!_showCallDetails || _selectedDate == null) {
      return const SizedBox.shrink();
    }

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 1),
        end: const Offset(0, 0),
      ).animate(_detailsSlideAnimation),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.cardBorder,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.accent.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSimpleCallDetailsHeader(),
            if (_isLoadingCallDetails)
              _buildLoadingState()
            else if (_selectedDateCalls.isEmpty)
              _buildEmptyCallState()
            else
              _buildSimpleCallList(),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleCallDetailsHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.phone, color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Call List',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _formatDetailDate(_selectedDate!),
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (!_isLoadingCallDetails)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_selectedDateCalls.length} calls',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _closeCallDetails,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, color: Colors.white, size: 16),
            ),
          ),
        ],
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
            Text(
              'Loading call details...',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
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
            Icon(Icons.phone_disabled, 
                 size: 48, 
                 color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              'No calls found for this date',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimpleCallList() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _selectedDateCalls.length,
        separatorBuilder: (context, index) => 
            Divider(color: Colors.grey[200], height: 1),
        itemBuilder: (context, index) {
          final call = _selectedDateCalls[index];
          return _buildSimpleCallItem(call);
        },
      ),
    );
  }

  Widget _buildSimpleCallItem(CallItem call) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  call.clientName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  call.callDate != null 
                    ? _formatCallDate(call.callDate!)
                    : 'No date available',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatCallDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final day = date.day.toString().padLeft(2, '0');
    final month = months[date.month - 1];
    final year = date.year;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day $month $year, $hour:$minute';
  }

  String _formatDetailDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    
    return '${days[date.weekday % 7]}, ${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Widget _buildNavButton(IconData icon, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F5F5), 
          shape: BoxShape.circle, 
          border: Border.all(color: const Color(0xFFE0E0E0))
        ),
        child: Icon(icon, size: 18, color: AppColors.textSecondary),
      ),
    );
  }

  String _formatWeekPeriod(DateTime weekStart) {
    final endDate = weekStart.add(const Duration(days: 6));
    return '${_formatDate(weekStart)} - ${_formatDate(endDate)}';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[date.month - 1]} ${date.day}';
  }

  String _formatMonth(DateTime date) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _logout(BuildContext context) {
    final dataService = Provider.of<DataService>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: const Text(
          'Are you sure you want to logout?', 
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16)
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text(
              'Cancel', 
              style: TextStyle(color: AppColors.textSecondary)
            )
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await dataService.clearSession();
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)
              ),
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
              decoration: BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off, color: Colors.white, size: 16),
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
              // Welcome Section
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Welcome, $salesPersonName",
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "$companyName • $branchName",
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 15),

              // Modern Reminder Bar
              _buildModernReminderAppBar(),

              const SizedBox(height: 20),

              // Quick Actions Section
              _buildQuickActionsSection(width, crossAxisCount, iconSize, items),

              const SizedBox(height: 25),
              
              // Loading State or Call Analytics
              if (!hasDataLoaded)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0), 
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: AppColors.primary),
                        SizedBox(height: 16),
                        Text(
                          'Loading dashboard...',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                    )
                  )
                )
              else ...[
                // Call Analytics Section (title only once)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    "Call Analytics", 
                    style: TextStyle(
                      fontSize: 18, 
                      fontWeight: FontWeight.bold, 
                      color: AppColors.textPrimary
                    )
                  ),
                ),
                const SizedBox(height: 15),
                _buildCallActivityBarGraph(),
                
                // Call Details Section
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
            Icon(Icons.copyright_rounded, color: Colors.grey[600], size: 14),
            const SizedBox(width: 8),
            Text(
              "Powered by Fresa Technologies", 
              style: TextStyle(
                fontSize: 12, 
                color: Colors.grey[600], 
                fontWeight: FontWeight.w500
              )
            ),
          ],
        ),
      ),
    );
  }
}
