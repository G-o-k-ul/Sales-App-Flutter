import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';

// Safe extension for List operations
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
  String salesPersonName = '';
  String userId = '';
  String companyName = '';
  String branchName = '';
  String employeeId = '';
  
  // Follow-up data for reminder
  List<Map<String, dynamic>> followupData = [];
  bool isLoadingFollowups = true;
  
  // Call data for weekly/monthly bar graph
  List<Map<String, dynamic>> callData = [];
  List<Map<String, dynamic>> monthlyCallData = [];
  bool isLoadingCalls = true;
  
  // Enhanced state management
  bool isLoadingUser = true;
  bool hasDataLoaded = false;
  bool isOnline = true;
  bool isRefreshing = false;
  
  // Chart view controls
  bool isWeeklyView = true; // true for weekly, false for monthly
  DateTime currentWeekStart = DateTime.now().subtract(Duration(days: DateTime.now().weekday - 1));
  DateTime currentMonth = DateTime.now();
  
  // Performance optimization - cache for expensive calculations
  final Map<String, dynamic> _cachedData = {};
  
  // Scroll controller to maintain position
  late ScrollController _scrollController;
  
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  late AnimationController _barAnimationController;
  late AnimationController _chartSwitchController;
  late Animation<double> _chartSwitchAnimation;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _initializeAnimations();
    _initializeDashboard();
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
    
    _chartSwitchController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _chartSwitchAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _chartSwitchController, curve: Curves.easeInOutCubic),
    );
    
    _barAnimationController.forward();
  }

  Future<void> _initializeDashboard() async {
    await Future.wait([
      _loadUserData(),
      _checkConnectivity(),
    ]);
    
    await Future.wait([
      _loadFollowupData(),
      _loadCallData(),
    ]);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _pulseController.dispose();
    _barAnimationController.dispose();
    _chartSwitchController.dispose();
    super.dispose();
  }

  // Enhanced user data loading
  Future<void> _loadUserData() async {
    if (!mounted) return;
    
    setState(() => isLoadingUser = true);
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      // Ensure session is loaded
      await dataService.loadSession();
      
      if (mounted) {
        setState(() {
          salesPersonName = dataService.salesPersonName ?? 'Sales Person';
          userId = dataService.userId ?? 'N/A';
          companyName = dataService.companyName ?? 'Company';
          branchName = dataService.branchName ?? 'Branch';
          employeeId = dataService.employeeRefId ?? 'N/A';
          isLoadingUser = false;
          hasDataLoaded = true;
        });
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      if (mounted) {
        setState(() {
          isLoadingUser = false;
          hasDataLoaded = true; // Set to true even on error to show UI
        });
      }
    }
  }

  // Check network connectivity
  Future<void> _checkConnectivity() async {
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final connectivity = await dataService.checkNetworkConnectivity();
      if (mounted) {
        setState(() => isOnline = connectivity);
      }
    } catch (e) {
      debugPrint('Error checking connectivity: $e');
      if (mounted) {
        setState(() => isOnline = false);
      }
    }
  }

  // Enhanced followup data loading
  Future<void> _loadFollowupData() async {
    if (!mounted) return;
    
    setState(() => isLoadingFollowups = true);
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      final followups = await dataService.getFollowupData();
      
      if (mounted) {
        setState(() {
          followupData = followups;
          isLoadingFollowups = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading follow-up data: $e');
      if (mounted) {
        setState(() => isLoadingFollowups = false);
      }
    }
  }

  // Enhanced call data loading
  Future<void> _loadCallData() async {
    if (!mounted) return;
    
    setState(() => isLoadingCalls = true);
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      
      // Load both weekly and monthly data with proper error handling
      List<Map<String, dynamic>> weeklyData;
      List<Map<String, dynamic>> monthlyData;
      
      try {
        // Use the enhanced DataService methods
        weeklyData = await dataService.getWeeklyCallData(currentWeekStart);
        monthlyData = await dataService.getMonthlyCallSummary(currentMonth);
      } catch (e) {
        debugPrint('Service methods error, using fallback: $e');
        weeklyData = await _generateWeeklyCallData();
        monthlyData = await _generateMonthlyCallData();
      }
      
      if (mounted) {
        setState(() {
          callData = weeklyData;
          monthlyCallData = monthlyData;
          isLoadingCalls = false;
        });
        
        // Clear cache when new data is loaded
        _cachedData.clear();
      }
    } catch (e) {
      debugPrint('Error loading call data: $e');
      if (mounted) {
        setState(() {
          callData = _generateMockWeeklyCallData();
          monthlyCallData = _generateMockMonthlyCallData();
          isLoadingCalls = false;
        });
      }
    }
  }

  // Pull-to-refresh functionality
  Future<void> _refreshDashboard() async {
    if (isRefreshing) return;
    
    setState(() => isRefreshing = true);
    
    try {
      // Clear cache
      _cachedData.clear();
      
      // Refresh all data
      await Future.wait([
        _checkConnectivity(),
        _loadUserData(),
        _loadFollowupData(),
        _loadCallData(),
      ]);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.refresh, color: Colors.white, size: 16),
                const SizedBox(width: 8),
                Text('Dashboard refreshed successfully'),
              ],
            ),
            backgroundColor: Color(0xFF4CAF50),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error refreshing dashboard: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error, color: Colors.white, size: 16),
                const SizedBox(width: 8),
                Text('Failed to refresh dashboard'),
              ],
            ),
            backgroundColor: Color(0xFFE53935),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isRefreshing = false);
      }
    }
  }

  // Generate weekly call data (enhanced)
  Future<List<Map<String, dynamic>>> _generateWeeklyCallData() async {
    final weekStart = currentWeekStart;
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final now = DateTime.now();
      final isToday = date.day == now.day && date.month == now.month && date.year == now.year;
      final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
      
      // Enhanced mock call data with realistic patterns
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

  // Generate monthly call data (enhanced)
  Future<List<Map<String, dynamic>>> _generateMonthlyCallData() async {
    final monthStart = DateTime(currentMonth.year, currentMonth.month, 1);
    final monthEnd = DateTime(currentMonth.year, currentMonth.month + 1, 0);
    final weeksInMonth = ((monthEnd.day + monthStart.weekday - 1) / 7).ceil();
    
    return List.generate(weeksInMonth, (weekIndex) {
      final weekStart = monthStart.add(Duration(days: weekIndex * 7 - monthStart.weekday + 1));
      final weekEnd = weekStart.add(Duration(days: 6));
      
      // Check if this is the current week
      final now = DateTime.now();
      final currentWeekStart = now.subtract(Duration(days: now.weekday - 1));
      final isCurrentWeek = weekStart.year == currentWeekStart.year &&
                           weekStart.month == currentWeekStart.month &&
                           weekStart.day == currentWeekStart.day;
      
      // Enhanced weekly call totals with realistic variations
      final baseTotal = 35;
      final weekVariation = (weekIndex * 8) % 25;
      final monthVariation = (currentMonth.month * 3) % 15;
      final totalCalls = baseTotal + weekVariation + monthVariation;
      
      return {
        'weekStart': weekStart.toIso8601String(),
        'weekEnd': weekEnd.toIso8601String(),
        'weekLabel': 'Week ${weekIndex + 1}',
        'calls': totalCalls,
        'isCurrentWeek': isCurrentWeek,
      };
    });
  }

  bool _isCurrentWeek(DateTime weekStart) {
    final now = DateTime.now();
    final currentWeekStart = now.subtract(Duration(days: now.weekday - 1));
    return weekStart.year == currentWeekStart.year &&
           weekStart.month == currentWeekStart.month &&
           weekStart.day == currentWeekStart.day;
  }

  // Mock data generators (enhanced fallback)
  List<Map<String, dynamic>> _generateMockWeeklyCallData() {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final isToday = date.day == now.day && date.month == now.month && date.year == now.year;
      final dayOfWeek = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index];
      
      // More realistic mock data
      int callCount;
      if (index < 5) { // Weekdays
        callCount = isToday ? 12 : (8 + (index * 2) + (now.millisecond % 5));
      } else { // Weekends
        callCount = isToday ? 3 : (1 + (now.millisecond % 3));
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

  List<Map<String, dynamic>> _generateMockMonthlyCallData() {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final weeksInMonth = ((monthEnd.day + monthStart.weekday - 1) / 7).ceil();
    
    return List.generate(weeksInMonth, (weekIndex) {
      final weekStart = monthStart.add(Duration(days: weekIndex * 7 - monthStart.weekday + 1));
      final isCurrentWeek = _isCurrentWeek(weekStart);
      
      // More realistic weekly totals
      final baseCalls = 40;
      final weekVariation = (weekIndex * 10) % 30;
      final randomVariation = (now.millisecond + weekIndex) % 20;
      
      return {
        'weekStart': weekStart.toIso8601String(),
        'weekLabel': 'Week ${weekIndex + 1}',
        'calls': baseCalls + weekVariation + randomVariation,
        'isCurrentWeek': isCurrentWeek,
      };
    });
  }

  void _switchToNextWeek() {
    setState(() {
      currentWeekStart = currentWeekStart.add(Duration(days: 7));
    });
    _refreshWeeklyData();
  }

  void _switchToPreviousWeek() {
    setState(() {
      currentWeekStart = currentWeekStart.subtract(Duration(days: 7));
    });
    _refreshWeeklyData();
  }

  void _switchToNextMonth() {
    setState(() {
      currentMonth = DateTime(currentMonth.year, currentMonth.month + 1, 1);
    });
    _refreshMonthlyData();
  }

  void _switchToPreviousMonth() {
    setState(() {
      currentMonth = DateTime(currentMonth.year, currentMonth.month - 1, 1);
    });
    _refreshMonthlyData();
  }

  Future<void> _refreshWeeklyData() async {
    final currentScrollOffset = _scrollController.hasClients ? _scrollController.offset : 0.0;
    
    setState(() => isLoadingCalls = true);
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      List<Map<String, dynamic>> weeklyData;
      
      try {
        weeklyData = await dataService.getWeeklyCallData(currentWeekStart);
      } catch (e) {
        weeklyData = await _generateWeeklyCallData();
      }
      
      if (mounted) {
        setState(() {
          callData = weeklyData;
          isLoadingCalls = false;
        });
        
        _cachedData.removeWhere((key, value) => key.contains('weekly'));
      }
    } catch (e) {
      final weeklyData = await _generateWeeklyCallData();
      setState(() {
        callData = weeklyData;
        isLoadingCalls = false;
      });
    }
    
    _barAnimationController.reset();
    _barAnimationController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          currentScrollOffset,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<void> _refreshMonthlyData() async {
    final currentScrollOffset = _scrollController.hasClients ? _scrollController.offset : 0.0;
    
    setState(() => isLoadingCalls = true);
    
    try {
      final dataService = Provider.of<DataService>(context, listen: false);
      List<Map<String, dynamic>> monthlyData;
      
      try {
        monthlyData = await dataService.getMonthlyCallSummary(currentMonth);
      } catch (e) {
        monthlyData = await _generateMonthlyCallData();
      }
      
      if (mounted) {
        setState(() {
          monthlyCallData = monthlyData;
          isLoadingCalls = false;
        });
        
        _cachedData.removeWhere((key, value) => key.contains('monthly'));
      }
    } catch (e) {
      final monthlyData = await _generateMonthlyCallData();
      setState(() {
        monthlyCallData = monthlyData;
        isLoadingCalls = false;
      });
    }
    
    _barAnimationController.reset();
    _barAnimationController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          currentScrollOffset,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _toggleChartView() {
    final currentScrollOffset = _scrollController.hasClients ? _scrollController.offset : 0.0;
    
    setState(() {
      isWeeklyView = !isWeeklyView;
    });
    _chartSwitchController.reset();
    _chartSwitchController.forward();
    _barAnimationController.reset();
    _barAnimationController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          currentScrollOffset,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  // Updated logout dialog - Removed icon, simple text
  void _logout(BuildContext context) {
    final dataService = Provider.of<DataService>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: const Text(
          'Are you sure you want to logout?',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 16,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Color(0xFF546E7A))),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => Center(
                  child: CircularProgressIndicator(color: Color(0xFF1565C0)),
                ),
              );
              
              await dataService.clearSession();
              
              if (mounted) {
                Navigator.pop(context);
                Navigator.pushReplacementNamed(context, '/login');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFE53935),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Logout'),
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
    double iconSize,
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
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  iconData, 
                  size: iconSize * 0.9,
                  color: color,
                ),
                SizedBox(height: iconSize * 0.18),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF263238),
                    letterSpacing: 0.2,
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
    if (width < 1200) return 5;
    return 6;
  }

  Widget _buildCallActivityBarGraph() {
    if (isLoadingCalls) {
      return _buildLoadingCallGraph();
    }

    try {
      return _buildEnhancedCallGraph();
    } catch (e) {
      debugPrint('Error building call graph: $e');
      return _buildErrorCallGraph();
    }
  }

  Widget _buildEnhancedCallGraph() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF1565C0).withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: Colors.white.withOpacity(0.8),
            blurRadius: 15,
            offset: const Offset(-5, -5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSimpleCallGraphHeader(),
          const SizedBox(height: 20),
          _buildCallGraphWithErrorHandling(),
          const SizedBox(height: 16),
          _buildCallSummaryStats(),
        ],
      ),
    );
  }

  Widget _buildSimpleCallGraphHeader() {
    final currentData = isWeeklyView ? callData : monthlyCallData;
    final totalCalls = currentData.fold<int>(0, (sum, item) {
      final calls = item['calls'];
      if (calls is int) return sum + calls;
      if (calls is String) return sum + (int.tryParse(calls) ?? 0);
      return sum;
    });
    
    return Column(
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF42A5F5), Color(0xFF1E88E5)],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF1565C0).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(
                isWeeklyView ? Icons.bar_chart_rounded : Icons.show_chart_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),
            
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isWeeklyView ? 'Weekly Calls' : 'Monthly Overview',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF263238),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$totalCalls calls this ${isWeeklyView ? 'week' : 'month'}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF546E7A),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            
            Row(
              children: [
                GestureDetector(
                  onTap: _toggleChartView,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Color(0xFFE0E0E0)),
                    ),
                    child: Icon(
                      isWeeklyView ? Icons.calendar_month : Icons.view_week,
                      color: Color(0xFF546E7A),
                      size: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/callList'),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF42A5F5), Color(0xFF1E88E5)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.list, color: Colors.white, size: 16),
                  ),
                ),
              ],
            ),
          ],
        ),
        
        const SizedBox(height: 16),
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            GestureDetector(
              onTap: isWeeklyView ? _switchToPreviousWeek : _switchToPreviousMonth,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Color(0xFFF8FBFF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Color(0xFFE3F2FD)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.chevron_left, size: 16, color: Color(0xFF546E7A)),
                    const SizedBox(width: 4),
                    Text(
                      'Previous',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF546E7A),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFE3F2FD), Color(0xFFBBDEFB)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Color(0xFF64B5F6).withOpacity(0.3)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isWeeklyView ? 'Current Week' : 'Current Month',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF1565C0),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _getCurrentPeriodLabel(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0D47A1),
                    ),
                  ),
                ],
              ),
            ),
            
            GestureDetector(
              onTap: isWeeklyView ? _switchToNextWeek : _switchToNextMonth,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Color(0xFFF8FBFF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Color(0xFFE3F2FD)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Next',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF546E7A),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 16, color: Color(0xFF546E7A)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCallGraphWithErrorHandling() {
    try {
      return _buildFixedCallGraph();
    } catch (e) {
      debugPrint('Error building call graph: $e');
      return Container(
        height: 120,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, color: Color(0xFFBDBDBD), size: 32),
              const SizedBox(height: 8),
              Text(
                'Chart data temporarily unavailable',
                style: TextStyle(color: Color(0xFF546E7A), fontSize: 12),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _loadCallData,
                child: Text('Retry', style: TextStyle(color: Color(0xFF1565C0))),
              ),
            ],
          ),
        ),
      );
    }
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
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                   'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}';
  }

  String _formatMonth(DateTime date) {
    const months = ['January', 'February', 'March', 'April', 'May', 'June',
                   'July', 'August', 'September', 'October', 'November', 'December'];
    return '${months[date.month - 1]} ${date.year}';
  }

  Widget _buildFixedCallGraph() {
    final currentData = isWeeklyView ? callData : monthlyCallData;
    if (currentData.isEmpty) {
      return Container(
        height: 120,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.bar_chart_outlined, color: Color(0xFFBDBDBD), size: 32),
              const SizedBox(height: 8),
              Text(
                'No data available for this period',
                style: TextStyle(color: Color(0xFF546E7A), fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }
    
    final maxCalls = currentData.fold<int>(0, (max, item) {
      final calls = item['calls'];
      int callValue = 0;
      if (calls is int) callValue = calls;
      else if (calls is String) callValue = int.tryParse(calls) ?? 0;
      return callValue > max ? callValue : max;
    });
    
    return Container(
      height: 140,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final barWidth = (constraints.maxWidth - 40) / currentData.length;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: currentData.asMap().entries.map((entry) {
              final index = entry.key;
              final dayData = entry.value;
              
              final callsValue = dayData['calls'];
              int calls = 0;
              if (callsValue is int) calls = callsValue;
              else if (callsValue is String) calls = int.tryParse(callsValue) ?? 0;
              
              final label = isWeeklyView 
                  ? (dayData['day'] as String? ?? 'N/A')
                  : (dayData['weekLabel'] as String? ?? 'Week ${index + 1}');
              final isHighlighted = isWeeklyView 
                  ? (dayData['isToday'] as bool? ?? false)
                  : (dayData['isCurrentWeek'] as bool? ?? false);
              final barHeight = maxCalls > 0 ? (calls / maxCalls) * 70.0 : 0.0;
              
              return AnimatedBuilder(
                animation: _barAnimationController,
                builder: (context, child) {
                  final animatedHeight = barHeight * _barAnimationController.value;
                  
                  return Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 18,
                            child: Center(
                              child: animatedHeight > 10 ? Text(
                                calls.toString(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: isHighlighted ? Color(0xFFE65100) : Color(0xFF546E7A),
                                ),
                                overflow: TextOverflow.clip,
                              ) : null,
                            ),
                          ),
                          
                          GestureDetector(
                            onTap: () => _showBarDetails(label, calls, dayData),
                            child: Container(
                              width: (barWidth * 0.6).clamp(16.0, 28.0),
                              height: animatedHeight.clamp(0.0, 70.0),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isHighlighted 
                                      ? [Color(0xFFFFB74D), Color(0xFFFF9800), Color(0xFFE65100)]
                                      : [Color(0xFF64B5F6), Color(0xFF42A5F5), Color(0xFF1E88E5)],
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                ),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(3),
                                  topRight: Radius.circular(3),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (isHighlighted ? Color(0xFFFF9800) : Color(0xFF42A5F5)).withOpacity(0.3),
                                    blurRadius: 2,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 6),
                          
                          SizedBox(
                            height: 20,
                            width: barWidth.clamp(30.0, 50.0),
                            child: Center(
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w600,
                                  color: isHighlighted ? Color(0xFFE65100) : Color(0xFF546E7A),
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }).toList(),
          );
        },
      ),
    );
  }

  void _showBarDetails(String label, int calls, Map<String, dynamic> data) {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart, color: Color(0xFF1565C0), size: 24),
                const SizedBox(width: 12),
                Text(
                  '$label Details',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Total Calls', calls.toString()),
            if (isWeeklyView && data['date'] != null) ...[
              _buildDetailRow('Date', _formatDetailDate(data['date'])),
              if (data['isToday'] == true)
                _buildDetailRow('Status', 'Today', highlight: true),
            ],
            if (!isWeeklyView && data['weekStart'] != null) ...[
              _buildDetailRow('Week Period', _formatWeekPeriod(data)),
              if (data['isCurrentWeek'] == true)
                _buildDetailRow('Status', 'Current Week', highlight: true),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/callList');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF1565C0),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('View All Calls'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF546E7A),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: highlight ? Color(0xFFE65100) : Color(0xFF263238),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDetailDate(dynamic date) {
    try {
      final dateTime = date is String ? DateTime.parse(date) : date as DateTime;
      return '${_formatDate(dateTime)}, ${dateTime.year}';
    } catch (e) {
      return 'Unknown';
    }
  }

  String _formatWeekPeriod(Map<String, dynamic> data) {
    try {
      final startDate = DateTime.parse(data['weekStart']);
      final endDate = DateTime.parse(data['weekEnd'] ?? data['weekStart']);
      return '${_formatDate(startDate)} - ${_formatDate(endDate)}';
    } catch (e) {
      return 'Unknown';
    }
  }

  Widget _buildLoadingCallGraph() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF1565C0).withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF64B5F6), Color(0xFF42A5F5)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Loading Call Analytics',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF263238),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Preparing your call activity data...',
                  style: TextStyle(
                    fontSize: 13,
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

  Widget _buildErrorCallGraph() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Color(0xFFE53935).withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF1565C0).withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFEF5350), Color(0xFFE53935)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.error_outline, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unable to Load Chart',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD32F2F),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'There was an error loading the call analytics',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF546E7A),
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _loadCallData,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFE53935),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: Text('Retry', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildCallSummaryStats() {
    final currentData = isWeeklyView ? callData : monthlyCallData;
    final totalCalls = currentData.fold<int>(0, (sum, item) {
      final calls = item['calls'];
      if (calls is int) return sum + calls;
      if (calls is String) return sum + (int.tryParse(calls) ?? 0);
      return sum;
    });
    final avgCalls = currentData.isNotEmpty ? (totalCalls / currentData.length) : 0.0;
    
    String todayCallsText = "0";
    
    try {
      if (isWeeklyView) {
        Map<String, dynamic>? todayData;
        for (var item in currentData) {
          if (item['isToday'] == true) {
            todayData = item;
            break;
          }
        }
        
        if (todayData != null) {
          final todayCalls = todayData['calls'];
          if (todayCalls is int) {
            todayCallsText = todayCalls.toString();
          } else if (todayCalls is String) {
            todayCallsText = todayCalls;
          }
        }
      } else {
        Map<String, dynamic>? currentWeekData;
        for (var item in currentData) {
          if (item['isCurrentWeek'] == true) {
            currentWeekData = item;
            break;
          }
        }
        
        if (currentWeekData != null) {
          final weekCalls = currentWeekData['calls'];
          if (weekCalls is int) {
            todayCallsText = weekCalls.toString();
          } else if (weekCalls is String) {
            todayCallsText = weekCalls;
          }
        }
      }
    } catch (e) {
      debugPrint('Error getting today/current week calls: $e');
      todayCallsText = "0";
    }
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildCallStat(
          'Total',
          totalCalls.toString(),
          Color(0xFF1565C0),
          Icons.phone_rounded,
        ),
        _buildCallStat(
          isWeeklyView ? 'Daily Avg' : 'Weekly Avg',
          avgCalls.toStringAsFixed(1),
          Color(0xFF4CAF50),
          Icons.trending_up_rounded,
        ),
        _buildCallStat(
          isWeeklyView ? 'Today' : 'This Week',
          todayCallsText,
          Color(0xFFFF9800),
          isWeeklyView ? Icons.today_rounded : Icons.date_range_rounded,
        ),
      ],
    );
  }

  Widget _buildCallStat(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Column(
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: color.withOpacity(0.8),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModernReminderAppBar() {
    if (isLoadingFollowups) {
      return _buildLoadingReminderBar();
    }

    final todayFollowups = _getFollowupsForDate(DateTime.now());
    final overdueFollowups = _getOverdueFollowups();
    final upcomingFollowups = _getUpcomingFollowups(7);

    bool hasUrgentReminders = overdueFollowups.isNotEmpty || todayFollowups.isNotEmpty;

    if (!hasUrgentReminders && upcomingFollowups.isEmpty) {
      return _buildAllClearReminderBar();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: hasUrgentReminders
              ? [Color(0xFFFFF3E0), Color(0xFFFFE0B2), Color(0xFFFFF8E1)]
              : [Color(0xFFE3F2FD), Color(0xFFBBDEFB), Color(0xFFE1F5FE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasUrgentReminders 
              ? Color(0xFFFFB74D).withOpacity(0.3) 
              : Color(0xFF64B5F6).withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: hasUrgentReminders
                ? Color(0xFFFF9800).withOpacity(0.2)
                : Color(0xFF1565C0).withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
          BoxShadow(
            color: Colors.white.withOpacity(0.8),
            blurRadius: 15,
            offset: const Offset(-5, -5),
          ),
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
                  scale: hasUrgentReminders ? _pulseAnimation : 
                         AlwaysStoppedAnimation(1.0),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: hasUrgentReminders
                            ? [Color(0xFFEF5350), Color(0xFFFF9800)]
                            : [Color(0xFF42A5F5), Color(0xFF1E88E5)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: hasUrgentReminders
                              ? Color(0xFFE53935).withOpacity(0.4)
                              : Color(0xFF1565C0).withOpacity(0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      hasUrgentReminders 
                          ? Icons.notifications_active_rounded
                          : Icons.schedule_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasUrgentReminders ? '🚨 Urgent Reminders' : '📅 Upcoming Tasks',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: hasUrgentReminders 
                              ? Color(0xFFBF360C) 
                              : Color(0xFF0D47A1),
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _buildReminderText(overdueFollowups, todayFollowups, upcomingFollowups),
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF546E7A),
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    _buildReminderActionButton(
                      Icons.visibility_rounded,
                      hasUrgentReminders ? Color(0xFFE53935) : Color(0xFF1565C0),
                      () => Navigator.pushNamed(context, '/followupList'),
                    ),
                  ],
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F5F5), Color(0xFFFAFAFA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFBDBDBD), Color(0xFF9E9E9E)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '📡 Loading Reminders...',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF546E7A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Fetching your follow-up data',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF757575),
                  ),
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
        gradient: LinearGradient(
          colors: [Color(0xFFE8F5E8), Color(0xFFC8E6C9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Color(0xFF4CAF50).withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Color(0xFF4CAF50).withOpacity(0.2),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF66BB6A), Color(0xFF4CAF50)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF4CAF50).withOpacity(0.4),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 24,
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
                    color: Color(0xFF2E7D32),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'No urgent follow-ups today - keep up the great work!',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF388E3C),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/followupList'),
            style: TextButton.styleFrom(
              backgroundColor: Color(0xFFA5D6A7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'View All',
              style: TextStyle(
                color: Color(0xFF2E7D32),
                fontWeight: FontWeight.w600,
              ),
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
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 16),
      ),
    );
  }

  String _buildReminderText(List overdueFollowups, List todayFollowups, List upcomingFollowups) {
    if (overdueFollowups.isNotEmpty) {
      return 'You have ${overdueFollowups.length} overdue follow-up${overdueFollowups.length > 1 ? 's' : ''} that need immediate attention!';
    } else if (todayFollowups.isNotEmpty) {
      return 'You have ${todayFollowups.length} follow-up${todayFollowups.length > 1 ? 's' : ''} scheduled for today. Stay on track!';
    } else if (upcomingFollowups.isNotEmpty) {
      return 'You have ${upcomingFollowups.length} follow-up${upcomingFollowups.length > 1 ? 's' : ''} coming up this week. Plan ahead!';
    }
    return 'All caught up! Great job staying on top of your follow-ups.';
  }

  List<Map<String, dynamic>> _getFollowupsForDate(DateTime date) {
    return followupData.where((followup) {
      try {
        final followupDateStr = followup['date']?.toString();
        if (followupDateStr == null || followupDateStr.isEmpty) return false;
        
        final followupDate = DateTime.parse(followupDateStr);
        return followupDate.year == date.year &&
               followupDate.month == date.month &&
               followupDate.day == date.day;
      } catch (e) {
        debugPrint('Error parsing followup date: $e');
        return false;
      }
    }).toList();
  }

  List<Map<String, dynamic>> _getUpcomingFollowups(int days) {
    final now = DateTime.now();
    final endDate = now.add(Duration(days: days));
    
    return followupData.where((followup) {
      try {
        final followupDateStr = followup['date']?.toString();
        if (followupDateStr == null || followupDateStr.isEmpty) return false;
        
        final followupDate = DateTime.parse(followupDateStr);
        return followupDate.isAfter(now.subtract(const Duration(days: 1))) &&
               followupDate.isBefore(endDate.add(const Duration(days: 1)));
      } catch (e) {
        debugPrint('Error parsing upcoming followup date: $e');
        return false;
      }
    }).toList();
  }

  List<Map<String, dynamic>> _getOverdueFollowups() {
    final now = DateTime.now();
    
    return followupData.where((followup) {
      try {
        final followupDateStr = followup['date']?.toString();
        if (followupDateStr == null || followupDateStr.isEmpty) return false;
        final followupDate = DateTime.parse(followupDateStr);
        return followupDate.isBefore(now);
      } 
      catch (e) {
        debugPrint('Error parsing overdue followup date: $e');
        return false;
      }
    }).toList();
  }

  Widget _buildNetworkStatusBar() {
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    int crossAxisCount = _getCrossAxisCount(width);
    double iconSize = width * 0.08;

    final items = [
      ['Call List', '/callList', FontAwesomeIcons.phone, Colors.blue],
      ['Call Entry', '/callEntry', FontAwesomeIcons.phoneVolume, Colors.green],
      ['Client List', '/clientList', FontAwesomeIcons.users, Colors.orange],
      ['Client Create', '/clientCreate', FontAwesomeIcons.userPlus, Colors.purple],
      ['Outstandings', '/outstandings', FontAwesomeIcons.wallet, Colors.teal],
      ['Follow-up', '/followupList', FontAwesomeIcons.reply, Colors.redAccent],
    ];

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFF1565C0),
              Color(0xFF42A5F5),
              Color(0xFF81D4FA),
              Color(0xFFE1F5FE),
              Color(0xFFF3F9FF),
              Colors.white,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.15, 0.35, 0.55, 0.75, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildNetworkStatusBar(),

              // AppBar
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF0D47A1),
                      Color(0xFF1565C0),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                padding: EdgeInsets.symmetric(horizontal: width * 0.04, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Image.asset(
                          'assets/logo.png',
                          width: 40,
                          height: 40,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(Icons.image_not_supported,
                                  color: Colors.white, size: 30),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'FRESA SALES',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => _logout(context),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const CircleAvatar(
                          radius: 20,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.person, color: Color(0xFF0D47A1), size: 26),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Scrollable content
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refreshDashboard,
                  color: Color(0xFF1565C0),
                  backgroundColor: Colors.white,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 15),

                        // UPDATED WELCOME CARD
                        if (hasDataLoaded) ...[
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 20),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withOpacity(0.9),
                                  Color(0xFFF8FBFF),
                                  Color(0xFFF3F9FF).withOpacity(0.8),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Color(0xFF64B5F6).withOpacity(0.3),
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0xFF1565C0).withOpacity(0.08),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                                BoxShadow(
                                  color: Colors.white.withOpacity(0.8),
                                  blurRadius: 8,
                                  offset: const Offset(-2, -2),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                // Welcome icon
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [Color(0xFF42A5F5), Color(0xFF1E88E5)],
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color(0xFF1565C0).withOpacity(0.3),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.waving_hand_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                
                                // Main content
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Welcome message with salesperson name
                                      Row(
                                        children: [
                                          Text(
                                            "Welcome, ",
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1565C0),
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              salesPersonName,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF263238),
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      
                                      // Company and branch in one compact line
                                      Row(
                                        children: [
                                          Icon(Icons.business_rounded, color: Color(0xFF42A5F5), size: 14),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              "$companyName • $branchName",
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF546E7A),
                                                fontWeight: FontWeight.w500,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                
                                // Refresh indicator if refreshing
                                if (isRefreshing) ...[
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF1565C0),
                                    ),
                                  ),
                                ],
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

                          // Dashboard Grid - DIRECTLY ON PAGE BACKGROUND (NO SEPARATE CONTAINER)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                            child: GridView.builder(
                              shrinkWrap: true, // Important: Don't make it scrollable
                              physics: const NeverScrollableScrollPhysics(), // Disable separate scrolling
                              itemCount: items.length,
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                childAspectRatio: 1.1,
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

                          // Call Analytics Section Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                "Call Analytics",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF263238),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 15),

                          // Enhanced Call Activity Bar Graph
                          _buildCallActivityBarGraph(),

                          const SizedBox(height: 80), // Space for fixed footer

                        ] else ...[
                          // Loading state for entire dashboard
                          Container(
                            padding: const EdgeInsets.all(40),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 4,
                                    color: Color(0xFF1565C0),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  'Loading Dashboard...',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF263238),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Please wait while we fetch your data',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF546E7A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 100),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // FIXED FOOTER AT BOTTOM
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.copyright_rounded,
                      color: Color(0xFF424242), // Medium Gray
                      size: 14,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "© Powered by Fresa Technologies",
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF424242), // Medium Gray
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
