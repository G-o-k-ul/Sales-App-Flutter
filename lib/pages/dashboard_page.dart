import 'dart:ui' as ui;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import '../services/data_service.dart';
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
    return CallDataPoint(
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      calls: map['calls'] as int? ?? 0,
      label: map['day']?.toString() ?? '',
      isToday: map['isToday'] as bool? ?? false,
    );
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
      debugPrint('Error parsing date: $dateValue');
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
      id: map['id']?.toString() ?? '',
      clientName: map['clientName']?.toString() ?? 'Unknown',
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      activity: map['activity']?.toString() ?? '',
      priority: map['priority']?.toString() ?? 'medium',
      status: map['status']?.toString() ?? 'pending',
    );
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
    final weekFromNow = today.add(Duration(days: 7));
    return date.isAfter(today) && date.isBefore(weekFromNow);
  }
}
class DashboardCache {
  static final Map<String, CachedData> _cache = {};
  static const Duration defaultTTL = Duration(minutes: 5);

  static void set<T>(String key, T data, {Duration? ttl}) {
    _cache[key] = CachedData(
      data: data,
      timestamp: DateTime.now(),
      ttl: ttl ?? defaultTTL,
    );
  }

  static T? get<T>(String key) {
    final cached = _cache[key];
    if (cached == null || cached.isExpired) {
      _cache.remove(key);
      return null;
    }
    return cached.data as T?;
  }

  static void clear() {
    _cache.clear();
  }
}

class CachedData {
  final dynamic data;
  final DateTime timestamp;
  final Duration ttl;

  CachedData({
    required this.data,
    required this.timestamp,
    required this.ttl,
  });

  bool get isExpired => DateTime.now().isAfter(timestamp.add(ttl));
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
extension SafeFirstWhere<T> on List<T> {
  T? safeFirstWhere(bool Function(T) test) {
    try {
      return firstWhere(test);
    } catch (e) {
      return null;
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
  List<CallDataPoint> monthlyCallData = [];
  Map<DateTime, int> dailyCallData = {};
  bool isLoadingCalls = true;
  
  // State management
  bool hasDataLoaded = false;
  bool isRefreshing = false;
  String? errorMessage;
  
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
    _initializeDashboard();
  }

  void _initializeControllers() {
    _scrollController = ScrollController();
    _weeklyPageController = PageController(initialPage: 1000);
    _monthlyPageController = PageController(initialPage: 1000);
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
    _refreshDebounce?.cancel();
    super.dispose();
  }
  Future<void> _loadUserData() async {
    if (!mounted) return;
    
    final cacheKey = 'user_data';
    final cachedData = DashboardCache.get<Map<String, String>>(cacheKey);
    
    if (cachedData != null) {
      setState(() {
        salesPersonName = cachedData['salesPersonName'] ?? 'Sales Person';
        companyName = cachedData['companyName'] ?? 'Company';
        branchName = cachedData['branchName'] ?? 'Branch';
        hasDataLoaded = true;
      });
      return;
    }

    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      await dataService.loadSession();
      
      if (mounted) {
        final userData = {
          'salesPersonName': dataService.salesPersonName ?? 'Sales Person',
          'companyName': dataService.companyName ?? 'Company',
          'branchName': dataService.branchName ?? 'Branch',
        };
        
        DashboardCache.set(cacheKey, userData);
        
        setState(() {
          salesPersonName = userData['salesPersonName']!;
          companyName = userData['companyName']!;
          branchName = userData['branchName']!;
          hasDataLoaded = true;
          errorMessage = null;
        });
      }
    } catch (e) {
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
      final followups = await dataService.getFollowupData();
      
      if (mounted) {
        final followupItems = followups.map((e) => FollowupItem.fromMap(e)).toList();
        
        setState(() {
          followupData = followupItems;
          isLoadingFollowups = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          followupData = [];
          isLoadingFollowups = false;
          errorMessage = 'Failed to load followup data';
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
        dataService.getMonthlyCallSummary(currentMonth),
        _loadDailyCallData(currentMonth),
      ]);
      
      if (mounted) {
        setState(() {
          callData = (results[0] as List<Map<String, dynamic>>)
              .map((e) => CallDataPoint.fromMap(e)).toList();
          monthlyCallData = (results[1] as List<Map<String, dynamic>>)
              .map((e) => CallDataPoint.fromMap(e)).toList();
          dailyCallData = results[2] as Map<DateTime, int>;
          isLoadingCalls = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          callData = [];
          monthlyCallData = [];
          dailyCallData = {};
          isLoadingCalls = false;
          errorMessage = 'Failed to load call data';
        });
      }
    }
  }

  Future<Map<DateTime, int>> _loadDailyCallData(DateTime month) async {
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final dailyData = await dataService.getDailyCallData(month);
      return dailyData;
    } catch (e) {
      return {};
    }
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
          borderRadius: BorderRadius.circular(8), // Reduced border radius
          splashColor: color.withOpacity(0.2),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4), // Reduced padding
            // NO SEPARATE BACKGROUND - Icons directly on page background
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  iconData, 
                  size: iconSize * 0.6, // REDUCED ICON SIZE (was 0.9)
                  color: color,
                ),
                SizedBox(height: iconSize * 0.12), // Reduced spacing
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10, // Reduced font size
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF263238),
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
    return 6; // INCREASED CROSS AXIS COUNT for more compact grid
  }
  Widget _buildMonthlyCalendarView() {
    // ALWAYS SHOW CALENDAR - EVEN IF NO DATA
    const int basePageIndex = 1000;
    
    return Container(
      height: 350,
      child: PageView.builder(
        controller: _monthlyPageController,
        onPageChanged: (page) => _onMonthPageChanged(page, basePageIndex),
        itemBuilder: (context, pageIndex) {
          return _buildMonthlyCalendarContent();
        },
      ),
    );
  }

  Widget _buildMonthlyCalendarContent() {
    return TableCalendar<int>(
      firstDay: DateTime(currentMonth.year, currentMonth.month, 1),
      lastDay: DateTime(currentMonth.year, currentMonth.month + 1, 0),
      focusedDay: _focusedDay,
      calendarFormat: _calendarFormat,
      eventLoader: (day) {
        final normalizedDay = DateTime(day.year, day.month, day.day);
        final calls = dailyCallData[normalizedDay];
        return calls != null ? [calls] : [];
      },
      startingDayOfWeek: StartingDayOfWeek.sunday,
      selectedDayPredicate: (day) => _isSameDay(_selectedDay!, day),
      onDaySelected: (selectedDay, focusedDay) {
        setState(() {
          _selectedDay = selectedDay;
          _focusedDay = focusedDay;
        });
      },
      onPageChanged: (focusedDay) {
        setState(() {
          _focusedDay = focusedDay;
          currentMonth = DateTime(focusedDay.year, focusedDay.month, 1);
        });
        _refreshMonthlyData();
      },
      calendarStyle: CalendarStyle(
        outsideDaysVisible: false,
        weekendTextStyle: TextStyle(color: Color(0xFF616161)),
        holidayTextStyle: TextStyle(color: Color(0xFFE57373)),
        defaultTextStyle: TextStyle(color: Color(0xFF424242)),
        todayDecoration: BoxDecoration(
          color: Color(0xFF42A5F5),
          shape: BoxShape.circle,
        ),
        selectedDecoration: BoxDecoration(
          color: Color(0xFF1E88E5),
          shape: BoxShape.circle,
        ),
        markerDecoration: BoxDecoration(
          color: Colors.transparent,
        ),
      ),
      calendarBuilders: CalendarBuilders(
        defaultBuilder: (context, date, _) {
          return _buildCalendarDay(date, false, false);
        },
        todayBuilder: (context, date, _) {
          return _buildCalendarDay(date, true, false);
        },
        selectedBuilder: (context, date, _) {
          return _buildCalendarDay(date, false, true);
        },
      ),
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
        leftChevronVisible: false,
        rightChevronVisible: false,
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Color(0xFF263238),
        ),
      ),
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: TextStyle(
          color: Color(0xFF546E7A),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        weekendStyle: TextStyle(
          color: Color(0xFF546E7A),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildCalendarDay(DateTime date, bool isToday, bool isSelected) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final calls = dailyCallData[normalizedDate] ?? 0;
    
    Color textColor = Color(0xFF424242);
    Color? backgroundColor;
    
    if (isToday) {
      backgroundColor = Color(0xFF42A5F5);
      textColor = Colors.white;
    } else if (isSelected) {
      backgroundColor = Color(0xFF1E88E5);
      textColor = Colors.white;
    }
    
    return GestureDetector(
      onTap: calls > 0 ? () => _onDateSelected(date) : null,
      child: Container(
        margin: EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
            if (calls > 0)
              _buildActivityBubble(calls, isToday || isSelected),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityBubble(int calls, bool isHighlighted) {
    // LARGER BUBBLE SIZE as requested earlier
    double bubbleSize = (calls / 8.0).clamp(0.6, 1.5) * 18 + 12;
    
    // DARK BLUE COLOR SCHEME
    Color bubbleColor;
    double opacity = 0.9;
    
    if (calls >= 20) {
      bubbleColor = Color(0xFF0D47A1).withOpacity(opacity);
    } else if (calls >= 15) {
      bubbleColor = Color(0xFF1565C0).withOpacity(opacity);
    } else if (calls >= 10) {
      bubbleColor = Color(0xFF1976D2).withOpacity(opacity);
    } else if (calls >= 8) {
      bubbleColor = Color(0xFF1E88E5).withOpacity(opacity);
    } else if (calls >= 5) {
      bubbleColor = Color(0xFF2196F3).withOpacity(opacity);
    } else if (calls >= 3) {
      bubbleColor = Color(0xFF42A5F5).withOpacity(opacity);
    } else {
      bubbleColor = Color(0xFF64B5F6).withOpacity(opacity);
    }
    
    if (isHighlighted) {
      bubbleColor = Colors.white.withOpacity(0.9);
    }
    
    return Container(
      width: bubbleSize,
      height: bubbleSize,
      decoration: BoxDecoration(
        color: bubbleColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: bubbleColor.withOpacity(0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: bubbleColor.withOpacity(0.4),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
    );
  }
  Widget _buildCallGraphHeader() {
    final currentData = isWeeklyView ? callData : monthlyCallData;
    final totalCalls = isWeeklyView 
      ? currentData.fold<int>(0, (sum, item) => sum + item.calls)
      : dailyCallData.values.fold<int>(0, (sum, calls) => sum + calls);
    
    return Column(
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF4DB6AC), Color(0xFF00897B)]
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF00897B).withOpacity(0.3), 
                    blurRadius: 8, 
                    offset: const Offset(0, 3)
                  )
                ],
              ),
              child: Icon(
                isWeeklyView ? Icons.bar_chart_rounded : Icons.calendar_today_rounded, 
                color: Colors.white, 
                size: 18
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Call Analytics', // SINGLE TITLE - NO DUPLICATION
                    style: TextStyle(
                      fontSize: 16, 
                      fontWeight: FontWeight.w700, 
                      color: Color(0xFF263238)
                    )
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$totalCalls calls this ${isWeeklyView ? 'week' : 'month'}', 
                    style: TextStyle(
                      fontSize: 12, 
                      color: Color(0xFF546E7A)
                    )
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.pushNamed(context, '/callList'),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(0xFFECEFF1), 
                  borderRadius: BorderRadius.circular(8)
                ),
                child: const Icon(
                  Icons.list, 
                  color: Color(0xFF546E7A), 
                  size: 16
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                _closeCallDetails();
                _toggleChartView();
              },
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Color(0xFFECEFF1), 
                  borderRadius: BorderRadius.circular(8)
                ),
                child: Icon(
                  isWeeklyView ? Icons.calendar_month : Icons.view_week, 
                  color: Color(0xFF546E7A), 
                  size: 16
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildNavButton(
              Icons.chevron_left, 
              () => isWeeklyView ? _switchWeek(-7) : _switchMonth(-1)
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: Color(0xFFF1F8E9), 
                  borderRadius: BorderRadius.circular(8)
                ),
                child: Text(
                  _getCurrentPeriodLabel(), // THIS SHOWS CORRECT SINGLE MONTH
                  textAlign: TextAlign.center, 
                  style: TextStyle(
                    fontSize: 12, 
                    fontWeight: FontWeight.w600, 
                    color: Color(0xFF558B2F)
                  )
                ),
              ),
            ),
            _buildNavButton(
              Icons.chevron_right, 
              () => isWeeklyView ? _switchWeek(7) : _switchMonth(1)
            ),
          ],
        ),
      ],
    );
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
      Future.delayed(Duration(milliseconds: 200), () {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent + 100,
            duration: Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        }
      });
    }
  }

  Future<void> _loadCallDetailsForDate(DateTime date) async {
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      final fromDate = _formatDateForOracle(date);
      final toDate = _formatDateForOracle(date.add(Duration(days: 1)));
      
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
      if (mounted) {
        setState(() {
          _selectedDateCalls = [];
          _isLoadingCallDetails = false;
        });
      }
    }
  }

  String _formatDateForOracle(DateTime date) {
    const months = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
    ];
    final day = date.day.toString().padLeft(2, '0');
    final month = months[date.month - 1];
    final year = date.year.toString();
    return '$day-$month-$year';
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
    _refreshDebounce = Timer(Duration(milliseconds: 300), () async {
      setState(() => isRefreshing = true);
      
      DashboardCache.clear();
      
      try {
        await Future.wait([
          _loadUserData(),
          _loadFollowupData(),
          _loadCallData(),
        ]);
        
        if (_showCallDetails && _selectedDate != null) {
          await _loadCallDetailsForDate(_selectedDate!);
        }
      } finally {
        if (mounted) {
          setState(() => isRefreshing = false);
        }
      }
    });
  }

  void _switchWeek(int days) {
    final newWeekStart = currentWeekStart.add(Duration(days: days));
    final now = DateTime.now();
    final currentWeek = _getCurrentWeekStart();
    
    if (newWeekStart.isAfter(currentWeek)) return;
    
    _closeCallDetails();
    setState(() => currentWeekStart = newWeekStart);
    _refreshWeeklyData();
  }

  void _switchMonth(int months) {
    final newMonth = DateTime(currentMonth.year, currentMonth.month + months, 1);
    final now = DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month, 1);
    
    if (newMonth.isAfter(currentMonthStart)) return;
    
    _closeCallDetails();
    setState(() {
      currentMonth = newMonth;
      _focusedDay = currentMonth;
    });
    _refreshMonthlyData();
  }

  void _toggleChartView() {
    setState(() {
      isWeeklyView = !isWeeklyView;
      _barAnimationController.reset();
      _barAnimationController.forward();
    });
    _refreshChartData();
  }

  Future<void> _refreshChartData() async {
    setState(() => isLoadingCalls = true);
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      if (isWeeklyView) {
        final weeklyData = await dataService.getWeeklyCallData(currentWeekStart);
        if (mounted) {
          setState(() {
            callData = weeklyData.map((e) => CallDataPoint.fromMap(e)).toList();
          });
        }
      } else {
        final results = await Future.wait([
          dataService.getMonthlyCallSummary(currentMonth),
          _loadDailyCallData(currentMonth),
        ]);
        if (mounted) {
          setState(() {
            monthlyCallData = (results[0] as List<Map<String, dynamic>>)
                .map((e) => CallDataPoint.fromMap(e)).toList();
            dailyCallData = results[1] as Map<DateTime, int>;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (isWeeklyView) {
            callData = [];
          } else {
            monthlyCallData = [];
            dailyCallData = {};
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() => isLoadingCalls = false);
        _barAnimationController.reset();
        _barAnimationController.forward();
      }
    }
  }

  Future<void> _refreshWeeklyData() => _refreshChartData();
  Future<void> _refreshMonthlyData() => _refreshChartData();

  Widget _buildWeeklyBarChartContent() {
    if (callData.isEmpty) {
      return _buildEmptyChart('No call data available', Icons.bar_chart);
    }

    final maxCalls = callData.fold<int>(0, (max, item) => item.calls > max ? item.calls : max);
    
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: callData.map((dataPoint) {
          final barHeight = maxCalls > 0 ? (dataPoint.calls / maxCalls) * 60.0 : 0.0;
          
          return Expanded(
            child: GestureDetector(
              onTap: dataPoint.calls > 0 ? () => _onDateSelected(dataPoint.date) : null,
              child: Container(
                color: Colors.transparent,
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      dataPoint.calls.toString(), 
                      style: TextStyle(
                        fontSize: 9, 
                        fontWeight: FontWeight.bold, 
                        color: dataPoint.isToday ? Color(0xFFE65100) : Color(0xFF546E7A)
                      )
                    ),
                    SizedBox(height: 4),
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
                                  ? [Color(0xFFFFB74D), Color(0xFFFF9800)]
                                  : [Color(0xFF64B5F6), Color(0xFF1E88E5)],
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
                        color: dataPoint.isToday ? Color(0xFFE65100) : Color(0xFF546E7A)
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

  Widget _buildCallActivityBarGraph() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05), 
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
    
    try {
      return isWeeklyView ? _buildWeeklyBarChart() : _buildMonthlyCalendarView();
    } catch (e) {
      return _buildErrorState();
    }
  }

  Widget _buildWeeklyBarChart() {
    if (callData.isEmpty) {
      return _buildEmptyChart('No call data available', Icons.bar_chart);
    }
    
    const int basePageIndex = 1000;
    
    return Container(
      height: 110,
      child: PageView.builder(
        controller: _weeklyPageController,
        onPageChanged: (page) => _onWeekPageChanged(page, basePageIndex),
        itemBuilder: (context, pageIndex) {
          return _buildWeeklyBarChartContent();
        },
      ),
    );
  }
  void _onWeekPageChanged(int page, int basePageIndex) {
    final weekOffset = (page - basePageIndex) * 7;
    final newWeekStart = _getCurrentWeekStart().add(Duration(days: weekOffset));
    final currentWeek = _getCurrentWeekStart();
    
    if (newWeekStart.isAfter(currentWeek)) {
      _weeklyPageController.animateToPage(
        basePageIndex,
        duration: Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }
    
    _closeCallDetails();
    setState(() => currentWeekStart = newWeekStart);
    _refreshWeeklyData();
  }

  void _onMonthPageChanged(int page, int basePageIndex) {
    final monthOffset = page - basePageIndex;
    final now = DateTime.now();
    final newMonth = DateTime(now.year, now.month + monthOffset, 1);
    final currentMonthStart = DateTime(now.year, now.month, 1);
    
    if (newMonth.isAfter(currentMonthStart)) {
      _monthlyPageController.animateToPage(
        basePageIndex,
        duration: Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
      return;
    }
    
    _closeCallDetails();
    setState(() {
      currentMonth = newMonth;
      _focusedDay = currentMonth;
    });
    _refreshMonthlyData();
  }
  Widget _buildEmptyChart(String message, IconData icon) {
    return Container(
      height: 110,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 32, color: Colors.grey[400]),
          SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(color: Colors.grey[600], fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingChart() {
    return Container(
      height: 110,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: Color(0xFF1E88E5)),
          SizedBox(height: 12),
          Text(
            'Loading chart data...',
            style: TextStyle(color: Colors.grey[600], fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      height: 110,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 32, color: Colors.red[300]),
          SizedBox(height: 8),
          Text(
            errorMessage ?? 'Could not load chart',
            style: TextStyle(color: Colors.red[600], fontSize: 12),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 8),
          ElevatedButton(
            onPressed: _refreshChartData,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFF1E88E5),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: Text('Retry', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildCallDetailsSection() {
    if (!_showCallDetails || _selectedDate == null) {
      return SizedBox.shrink();
    }

    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset(0, 1),
        end: Offset(0, 0),
      ).animate(_detailsSlideAnimation),
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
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
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1E88E5), Color(0xFF1565C0)],
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.phone, color: Colors.white, size: 20),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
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
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_selectedDateCalls.length} calls',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          SizedBox(width: 8),
          GestureDetector(
            onTap: _closeCallDetails,
            child: Container(
              padding: EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, color: Colors.white, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          children: [
            CircularProgressIndicator(color: Color(0xFF1E88E5)),
            SizedBox(height: 12),
            Text(
              'Loading call details...',
              style: TextStyle(
                color: Colors.grey[600],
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
            SizedBox(height: 12),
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
      constraints: BoxConstraints(maxHeight: 300),
      child: ListView.separated(
        padding: EdgeInsets.all(16),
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
      padding: EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  call.clientName,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF263238),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 4),
                Text(
                  call.callDate != null 
                    ? _formatCallDate(call.callDate!)
                    : 'No date available',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF546E7A),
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
  Widget _buildModernReminderAppBar() {
    if (isLoadingFollowups && followupData.isEmpty) {
      return _buildAllClearReminderBar();
    }

    final analysis = SmartReminderSystem.analyzeReminders(followupData);

    if (!analysis.hasAnyItems) {
      return _buildAllClearReminderBar();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: analysis.hasUrgentItems 
            ? [Color(0xFFFFF3E0), Color(0xFFFFE0B2)] 
            : [Color(0xFFE3F2FD), Color(0xFFBBDEFB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (analysis.hasUrgentItems 
            ? Color(0xFFFFB74D) 
            : Color(0xFF64B5F6)
          ).withOpacity(0.3), 
          width: 1.5
        ),
        boxShadow: [
          BoxShadow(
            color: (analysis.hasUrgentItems 
              ? Color(0xFFFF9800) 
              : Color(0xFF1565C0)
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
                    : AlwaysStoppedAnimation(1.0),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: analysis.hasUrgentItems 
                          ? [Color(0xFFEF5350), Color(0xFFFF9800)] 
                          : [Color(0xFF42A5F5), Color(0xFF1E88E5)]
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: (analysis.hasUrgentItems 
                            ? Color(0xFFE53935) 
                            : Color(0xFF1565C0)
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
                            ? Color(0xFFBF360C) 
                            : Color(0xFF0D47A1)
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        SmartReminderSystem.generateReminderMessage(analysis), 
                        style: TextStyle(
                          fontSize: 13, 
                          color: Color(0xFF546E7A)
                        )
                      ),
                    ],
                  ),
                ),
                _buildReminderActionButton(
                  Icons.visibility_rounded, 
                  analysis.hasUrgentItems 
                    ? Color(0xFFE53935) 
                    : Color(0xFF1565C0), 
                  () => Navigator.pushNamed(context, '/followupList')
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAllClearReminderBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)]
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Color(0xFF4CAF50).withOpacity(0.3), 
          width: 1.5
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF4CAF50).withOpacity(0.1), 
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
              gradient: LinearGradient(
                colors: [Color(0xFF66BB6A), Color(0xFF4CAF50)]
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF4CAF50).withOpacity(0.4), 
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
          Expanded(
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
                const SizedBox(height: 4),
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
              backgroundColor: Color(0xFFA5D6A7), 
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)
              )
            ),
            child: Text(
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
  Widget _buildNavButton(IconData icon, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Color(0xFFF5F5F5), 
          shape: BoxShape.circle, 
          border: Border.all(color: Color(0xFFE0E0E0))
        ),
        child: Icon(icon, size: 18, color: Color(0xFF546E7A)),
      ),
    );
  }

  String _getCurrentPeriodLabel() {
    if (isWeeklyView) {
      final endDate = currentWeekStart.add(Duration(days: 6));
      return '${_formatDate(currentWeekStart)} - ${_formatDate(endDate)}';
    } else {
      return _formatMonth(currentMonth);
    }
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
          style: TextStyle(color: Colors.black87, fontSize: 16)
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: Text(
              'Cancel', 
              style: TextStyle(color: Color(0xFF546E7A))
            )
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await dataService.clearSession();
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFE53935),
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
    double iconSize = width * 0.08; // REDUCED ICON SIZE

    final items = [
      ['Call List', '/callList', FontAwesomeIcons.phone, Color(0xFF2979FF)],
      ['Call Entry', '/callEntry', FontAwesomeIcons.phoneVolume, Color(0xFF00C853)],
      ['Client List', '/clientList', FontAwesomeIcons.users, Color(0xFFFF9100)],
      ['Client Create', '/clientCreate', FontAwesomeIcons.userPlus, Color(0xFF651FFF)],
      ['Outstandings', '/outstandings', FontAwesomeIcons.wallet, Color(0xFF00B8D4)],
      ['Follow-up', '/followupList', FontAwesomeIcons.solidFlag, Color(0xFFDD2C00)],
    ];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Color(0xFFF4F6F8),
      appBar: AppBar(
        backgroundColor: Colors.blue[900],
        elevation: 4.0,
        titleSpacing: 0,
        iconTheme: IconThemeData(color: Colors.white),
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
          GestureDetector(
            onTap: () => _logout(context),
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: const CircleAvatar(
                radius: 20, 
                backgroundColor: Colors.white, 
                child: Icon(
                  Icons.person, 
                  color: Color(0xFF0D47A1), 
                  size: 26
                )
              ),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            UserAccountsDrawerHeader(
              accountName: Text(
                salesPersonName, 
                style: TextStyle(
                  fontWeight: FontWeight.bold, 
                  fontSize: 16
                )
              ),
              accountEmail: Text(companyName),
              currentAccountPicture: CircleAvatar(
                backgroundColor: Colors.white, 
                child: Icon(
                  Icons.person, 
                  size: 40, 
                  color: Color(0xFF0D47A1)
                )
              ),
              decoration: BoxDecoration(color: Color(0xFF1565C0)),
            ),
            ...items.map((item) => ListTile(
              leading: Icon(
                item[2] as IconData, 
                color: Color(0xFF0D47A1), 
                size: 20
              ),
              title: Text(item[0] as String),
              onTap: () => _navigateTo(context, item[1] as String),
            )),
            Divider(),
            ListTile(
              leading: Icon(Icons.logout, color: Colors.red[700]),
              title: Text('Logout'),
              onTap: () {
                Navigator.pop(context);
                _logout(context);
              },
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshDashboard,
        color: Color(0xFF1565C0),
        backgroundColor: Colors.white,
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
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF263238)
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "$companyName • $branchName",
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 15),

              // Modern Reminder AppBar
              _buildModernReminderAppBar(),

              const SizedBox(height: 20),

              // Quick Actions
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Quick Actions",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF263238),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 15),

              // UPDATED DASHBOARD GRID - ICONS DIRECTLY ON BACKGROUND, REDUCED SIZE
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount, // Now 6 for mobile, more compact
                    mainAxisSpacing: 6, // REDUCED SPACING
                    crossAxisSpacing: 6, // REDUCED SPACING
                    childAspectRatio: 0.9, // SLIGHTLY REDUCED ASPECT RATIO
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

              const SizedBox(height: 25),
              
              // Loading State or Call Analytics
              if (!hasDataLoaded)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0), 
                    child: Column(
                      children: [
                        CircularProgressIndicator(color: Color(0xFF1565C0)),
                        SizedBox(height: 16),
                        Text(
                          'Loading dashboard...',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    )
                  )
                )
              else ...[
                // Call Analytics Section
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    "Call Analytics", 
                    style: TextStyle(
                      fontSize: 18, 
                      fontWeight: FontWeight.bold, 
                      color: Color(0xFF263238)
                    )
                  ),
                ),
                const SizedBox(height: 15),
                _buildCallActivityBarGraph(),
                
                // Call Details Section (appears when date is selected)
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
              "© Powered by Fresa Technologies", 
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
