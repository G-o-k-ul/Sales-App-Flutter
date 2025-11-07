import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';
import 'call_entry_page.dart';
import 'dashboard_page.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

// Color Constants for consistency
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
}

class CallListPage extends StatefulWidget {
  final DataService? dataService;
  final DateTime? initialFromDate;
  final DateTime? initialToDate;
  final String? filterTitle;

  const CallListPage({
    super.key, 
    this.dataService,
    this.initialFromDate,
    this.initialToDate,
    this.filterTitle,
  });

  @override
  State<CallListPage> createState() => _CallListPageState();
}

class _CallListPageState extends State<CallListPage> with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> calls = [];
  List<Map<String, dynamic>> filteredCalls = [];
  final TextEditingController searchController = TextEditingController();
  
  bool isLoading = true;
  bool hasError = false;
  DateTime? lastUpdated;
  Timer? _refreshTimer;
  Timer? _searchDebounce;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  DateTime? fromDate;
  DateTime? toDate;
  late DataService dataService;

  final DateFormat _displayDateFormat = DateFormat('dd-MMM HH:mm:ss');
  final DateFormat _apiDateFormat = DateFormat('dd-MMM-yy');
  final DateFormat _uiDateFormat = DateFormat('dd-MM-yyyy');

  bool get isFilteredView => widget.initialFromDate != null || widget.initialToDate != null;
  String get pageTitle => widget.filterTitle ?? 'Call List';

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(_animationController);

    _initializeDataService();
    _setDateRange();
    _loadCallsFromApi();

    if (!isFilteredView) {
      _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _loadCallsFromApi();
      });
    }
  }

  void _initializeDataService() {
    if (widget.dataService != null) {
      dataService = widget.dataService!;
    } else {
      dataService = Provider.of<DataService>(context, listen: false);
    }
  }

  void _setDateRange() {
    if (widget.initialFromDate != null || widget.initialToDate != null) {
      fromDate = widget.initialFromDate;
      toDate = widget.initialToDate;
      
      debugPrint('=== CALL LIST FILTER APPLIED ===');
      debugPrint('From Date: $fromDate');
      debugPrint('To Date: $toDate');
      debugPrint('Filter Title: ${widget.filterTitle}');
      debugPrint('================================');
    } else {
      fromDate = DateTime(2022, 1, 1);
      toDate = DateTime(2026, 12, 31);
    }
  }

  String _formatDateForApi(DateTime date) {
    try {
      final formatter = DateFormat('dd-MMM-yy', 'en_US');
      String formattedDate = formatter.format(date);
      List<String> dateParts = formattedDate.split('-');
      
      String day = dateParts[0].padLeft(2, '0');
      String month = dateParts[1].toUpperCase();
      String year = dateParts[2];
      
      return '$day-$month-$year';
    } catch (e) {
      debugPrint('Error formatting date for API: $e');
      return _apiDateFormat.format(date).toUpperCase();
    }
  }

  Future<void> _loadCallsFromApi() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    try {
      debugPrint('=== LOADING CALLS FROM API ===');
      debugPrint('From Date: $fromDate');
      debugPrint('To Date: $toDate');
      
      final String? fromDateStr = fromDate != null ? _formatDateForApi(fromDate!) : null;
      final String? toDateStr = toDate != null ? _formatDateForApi(toDate!) : null;
      
      debugPrint('API From Date: $fromDateStr');
      debugPrint('API To Date: $toDateStr');

      final List<Map<String, dynamic>> messageList = await dataService.getCalls(
        fromDate: fromDateStr,
        toDate: toDateStr,
      );

      debugPrint('API returned ${messageList.length} calls');

      calls = messageList.map((e) {
        return {
          "ref_id": e['ref_id']?.toString() ?? '',
          "client_name": e['client_name']?.toString() ?? 'N/A',
          "address": e['address']?.toString() ?? 'N/A',
          "contact_name": e['contact_name']?.toString() ?? 'N/A',
          "contact_no": e['contact_no']?.toString() ?? 'N/A',
          "call_date": e['call_date']?.toString() ?? '',
          "call_activity": e['call_activity']?.toString() ?? '',
          "remarks": e['remarks']?.toString() ?? '',
          "services": e['services']?.toString() ?? '',
          "client_remarks": e['client_remarks']?.toString() ?? '',
          "followup_date": e['followup_date']?.toString() ?? '',
          "email_to": e['email_to']?.toString() ?? '',
          "followup_activity": e['followup_activity']?.toString() ?? '',
          
          "_normalized_date": _normalizeCallDate(e['call_date']?.toString()),
          "_display_date": _formatDateForDisplay(e['call_date']?.toString()),
        };
      }).toList();

      calls.sort((a, b) {
        final dateA = a['_normalized_date'] as DateTime?;
        final dateB = b['_normalized_date'] as DateTime?;
        if (dateA == null || dateB == null) return 0;
        return dateB.compareTo(dateA);
      });

      setState(() {
        filteredCalls = List.from(calls);
        isLoading = false;
        lastUpdated = DateTime.now();
        _animationController.forward();
      });

      debugPrint('Successfully loaded and processed ${calls.length} calls');
      
    } catch (e) {
      debugPrint('API Error: $e');
      setState(() {
        isLoading = false;
        hasError = true;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Error loading calls: ${e.toString()}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  DateTime? _normalizeCallDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty || dateStr == 'N/A') return null;
    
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
      debugPrint('Error normalizing call date: $dateStr - $e');
    }
    
    return null;
  }

  String _formatDateForDisplay(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty || dateStr == 'N/A') return '-';
    
    final normalizedDate = _normalizeCallDate(dateStr);
    if (normalizedDate == null) return dateStr;
    
    try {
      return _uiDateFormat.format(normalizedDate);
    } catch (e) {
      return dateStr;
    }
  }

  void _filterCalls(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        filteredCalls = query.isEmpty
            ? List.from(calls)
            : calls.where((c) {
                final client = (c['client_name'] ?? '').toLowerCase();
                final contact = (c['contact_name'] ?? '').toLowerCase();
                final mobile = (c['contact_no'] ?? '').toLowerCase();
                final activity = (c['call_activity'] ?? '').toLowerCase();
                final refId = (c['ref_id'] ?? '').toLowerCase();
                final remarks = (c['remarks'] ?? '').toLowerCase();
                
                final searchTerm = query.toLowerCase();
                
                return client.contains(searchTerm) ||
                    contact.contains(searchTerm) ||
                    mobile.contains(searchTerm) ||
                    activity.contains(searchTerm) ||
                    refId.contains(searchTerm) ||
                    remarks.contains(searchTerm);
              }).toList();
        _animationController.reset();
        _animationController.forward();
      });
    });
  }

  Future<void> _navigateToCreateCall() async {
    final newCall = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CallEntryPage(dataService: dataService),
      ),
    );

    if (!mounted || newCall == null) return;

    if (newCall['success'] == true) {
      _loadCallsFromApi();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
              SizedBox(width: 10),
              Text('Call created successfully', style: TextStyle(fontSize: 13)),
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

  Future<void> _openDialer(String phoneNumber) async {
    if (phoneNumber.isEmpty || phoneNumber == 'N/A') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.warning_outlined, color: Colors.white, size: 18),
              SizedBox(width: 10),
              Text('Phone number is not available', style: TextStyle(fontSize: 13)),
            ],
          ),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }
    
    try {
      final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
      if (!await launchUrl(launchUri)) {
        throw Exception('Could not launch dialer');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Could not open dialer: $e', style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    }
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

  void _handleBackNavigation() {
    if (isFilteredView) {
      Navigator.pushReplacement(
        context, 
        MaterialPageRoute(builder: (_) => const DashboardPage())
      );
    } else {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    searchController.dispose();
    _refreshTimer?.cancel();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final padding = width * 0.04;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(width, padding),
            _buildTitleAndCreateButton(padding),
            _buildSearchField(padding),
            if (isFilteredView) _buildFilterInfo(padding),
            const SizedBox(height: 8),
            _buildCallList(padding, width),
            _buildFooter(width),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(double width, double padding) {
    return Container(
      color: AppColors.primaryDark,
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: _handleBackNavigation,
              ),
              Image.asset(
                'assets/logo.png',
                width: width * 0.08,
                height: width * 0.08,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.image_not_supported,
                        color: Colors.white, size: 30),
              ),
              SizedBox(width: width * 0.02),
              const Text('FRESA SALES',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18)),
            ],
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
    );
  }

  Widget _buildTitleAndCreateButton(double padding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pageTitle,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)
              ),
              Row(
                children: [
                  Text(
                    'Total: ${calls.length} calls',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)
                  ),
                  if (filteredCalls.length != calls.length) ...[
                    const Text(' • ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(
                      'Filtered: ${filteredCalls.length}',
                      style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)
                    ),
                  ],
                ],
              ),
            ],
          ),
          ElevatedButton(
            onPressed: _navigateToCreateCall,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: AppColors.cardBorder, width: 1.5),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('+',
                    style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary)),
                SizedBox(width: 4),
                Text('Create',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(double padding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding),
      child: TextField(
        controller: searchController,
        onChanged: _filterCalls,
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: 'Search by Client / Contact / Mobile / Activity / Ref ID',
          hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: AppColors.primary),
          suffixIcon: searchController.text.isNotEmpty 
            ? IconButton(
                icon: const Icon(Icons.clear, color: AppColors.textSecondary),
                onPressed: () {
                  searchController.clear();
                  _filterCalls('');
                },
              )
            : null,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppColors.cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        ),
      ),
    );
  }

  Widget _buildFilterInfo(double padding) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: padding, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.surface, const Color(0xFFBBDEFB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accent.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.filter_list, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _getFilterDescription(),
              style: const TextStyle(
                fontSize: 12, 
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => CallListPage(dataService: dataService),
                ),
              );
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
            child: const Text(
              'View All',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getFilterDescription() {
    if (fromDate != null && toDate != null) {
      final isSameDay = fromDate!.year == toDate!.year && 
                        fromDate!.month == toDate!.month && 
                        fromDate!.day == toDate!.day;
      
      if (isSameDay) {
        return 'Showing calls for ${_uiDateFormat.format(fromDate!)}';
      } else {
        return 'Showing calls from ${_uiDateFormat.format(fromDate!)} to ${_uiDateFormat.format(toDate!)}';
      }
    } else if (fromDate != null) {
      return 'Showing calls from ${_uiDateFormat.format(fromDate!)}';
    } else if (toDate != null) {
      return 'Showing calls up to ${_uiDateFormat.format(toDate!)}';
    }
    
    return 'Filtered view';
  }

  Widget _buildCallList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadCallsFromApi,
        color: AppColors.primary,
        backgroundColor: Colors.white,
        child: isLoading
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: AppColors.primary),
                    SizedBox(height: 16),
                    Text(
                      'Loading calls...',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              )
            : hasError
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: AppColors.error),
                        const SizedBox(height: 16),
                        const Text(
                          "Failed to load call data.",
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          "Please check your connection and try again.",
                          style: TextStyle(color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadCallsFromApi,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: filteredCalls.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.phone_disabled, size: 48, color: Colors.grey),
                                const SizedBox(height: 16),
                                Text(
                                  searchController.text.isNotEmpty 
                                    ? 'No calls found matching your search'
                                    : 'No calls found',
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (searchController.text.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () {
                                      searchController.clear();
                                      _filterCalls('');
                                    },
                                    child: const Text(
                                      'Clear search',
                                      style: TextStyle(color: AppColors.primary),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredCalls.length,
                            itemBuilder: (context, index) {
                              final call = filteredCalls[index];
                              return _buildCallCard(call, index);
                            },
                          ),
                  ),
      ),
    );
  }

  // ✅ UPDATED: Simplified call card without blue info icon - only call button
  Widget _buildCallCard(Map<String, dynamic> call, int index) {
    final hasPhone = call['contact_no'] != null && 
                     call['contact_no'] != 'N/A' && 
                     call['contact_no'].toString().trim().isNotEmpty;

    return Card(
      color: Colors.white,
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.cardBorder.withOpacity(0.3)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(
          '${call['client_name']} ${call['contact_name'] != 'N/A' && call['contact_name'].toString().trim().isNotEmpty ? '• ${call['contact_name']}' : ''}',
          style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: AppColors.textPrimary),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            if (call['call_activity'] != null && call['call_activity'].toString().trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.work_outline, size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        call['call_activity'],
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            if (hasPhone)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.phone, size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      call['contact_no'],
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                const Icon(Icons.access_time, size: 12, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Text(
                  call['_display_date'] ?? _formatDateForDisplay(call['call_date']),
                  style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
        // Only show call button if phone number exists
        trailing: hasPhone ? Container(
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IconButton(
            icon: const Icon(Icons.call, color: AppColors.success, size: 20),
            onPressed: () => _openDialer(call['contact_no']),
            tooltip: 'Call ${call['contact_no']}',
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
        ) : null,
        // Card tap opens details
        onTap: () => _showCallDetailsBottomSheet(context, call),
      ),
    );
  }

  Widget _buildFooter(double width) {
    return Container(
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          if (lastUpdated != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Last updated: ${_displayDateFormat.format(lastUpdated!)}',
                style: TextStyle(
                    fontSize: width * 0.025, color: AppColors.textSecondary),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.copyright_rounded, color: Colors.grey[600], size: 14),
              const SizedBox(width: 8),
              Text(
                'Powered by Fresa Technologies',
                style: TextStyle(
                    fontSize: width * 0.025, 
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ✅ UPDATED: Details page with key-value format like client list
  void _showCallDetailsBottomSheet(BuildContext context, Map<String, dynamic> call) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return AnimatedPadding(
          duration: const Duration(milliseconds: 300),
          padding: MediaQuery.of(context).viewInsets,
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.7,
            minChildSize: 0.5,
            maxChildSize: 0.9,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  children: [
                    // Handle bar
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    
                    // Header
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Call Details',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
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
                    
                    // ✅ UPDATED: Content with key-value format and reduced gaps
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(12), // Reduced from 16
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16), // Reduced from 20
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.cardBorder.withOpacity(0.3)),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.accent.withOpacity(0.1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Client Name Header
                              Center(
                                child: Column(
                                  children: [
                                    Text(
                                      call['client_name'] ?? 'Unknown Client',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 20, // Reduced from 22
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (call['ref_id'] != null && call['ref_id'].toString().trim().isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppColors.accent.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            'Ref: ${call['ref_id']}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              
                              const SizedBox(height: 16), // Reduced from 24
                              
                              // ✅ UPDATED: All details in key-value format
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Basic Information
                                  _buildKeyValueRow('Client Name', call['client_name']),
                                  _buildKeyValueRow('Contact Name', call['contact_name']),
                                  _buildKeyValueRow('Mobile Number', call['contact_no'], 
                                    action: _canCall(call['contact_no']) 
                                      ? () => _openDialer(call['contact_no'])
                                      : null,
                                    actionText: 'Call',
                                  ),
                                  _buildKeyValueRow('Email', call['email_to']),
                                  _buildKeyValueRow('Address', call['address']),
                                  
                                  // Compact separator
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                    child: Divider(color: AppColors.cardBorder),
                                  ),
                                  
                                  // Call Information
                                  _buildKeyValueRow('Call Date', 
                                    call['_display_date'] ?? _formatDateForDisplay(call['call_date'])),
                                  _buildKeyValueRow('Activity', call['call_activity']),
                                  _buildKeyValueRow('Services', call['services']),
                                  
                                  // Follow-up Information (if exists)
                                  if (_hasFollowup(call)) ...[
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                      child: Divider(color: AppColors.cardBorder),
                                    ),
                                    _buildKeyValueRow('Follow-up Date', 
                                      _formatDateForDisplay(call['followup_date'])),
                                    _buildKeyValueRow('Follow-up Activity', call['followup_activity']),
                                  ],
                                  
                                  // Remarks (if exists)
                                  if (_hasRemarks(call)) ...[
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                      child: Divider(color: AppColors.cardBorder),
                                    ),
                                    if (call['remarks'] != null && call['remarks'].toString().trim().isNotEmpty)
                                      _buildKeyValueRow('Our Remarks', call['remarks'], multiline: true),
                                    if (call['client_remarks'] != null && call['client_remarks'].toString().trim().isNotEmpty)
                                      _buildKeyValueRow('Client Remarks', call['client_remarks'], multiline: true),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ✅ UPDATED: Key-Value row widget for details page (same as client list)
  Widget _buildKeyValueRow(
    String key, 
    dynamic value, {
    VoidCallback? action,
    String? actionText,
    bool multiline = false,
  }) {
    final hasValue = _hasValue(value);
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 8), // Reduced from 12
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Key
          SizedBox(
            width: 120,
            child: Text(
              '$key:',
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          
          // Value and Action
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hasValue ? value.toString() : '',
                        style: TextStyle(
                          fontSize: 14,
                          color: hasValue ? AppColors.textPrimary : Colors.grey,
                          fontWeight: hasValue ? FontWeight.w500 : FontWeight.normal,
                          height: multiline ? 1.3 : 1.1, // Reduced line height
                        ),
                        maxLines: multiline ? null : 2, // Reduced from 3
                        overflow: multiline ? null : TextOverflow.ellipsis,
                      ),
                    ),
                    // Action button (if provided)
                    if (action != null && actionText != null && hasValue) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: action,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.success.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.success.withOpacity(0.3)),
                          ),
                          child: Text(
                            actionText,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.success,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ✅ UPDATED: Helper method to check if value exists and is not empty
  bool _hasValue(dynamic value) {
    return value != null && 
           value != 'N/A' && 
           value.toString().trim().isNotEmpty;
  }

  // Helper methods
  bool _canCall(dynamic phoneNumber) {
    return phoneNumber != null && 
           phoneNumber != 'N/A' && 
           phoneNumber.toString().trim().isNotEmpty;
  }

  bool _hasFollowup(Map<String, dynamic> call) {
    return (call['followup_date'] != null && 
            call['followup_date'].toString().trim().isNotEmpty &&
            call['followup_date'] != 'N/A') ||
           (call['followup_activity'] != null && 
            call['followup_activity'].toString().trim().isNotEmpty &&
            call['followup_activity'] != 'N/A');
  }

  bool _hasRemarks(Map<String, dynamic> call) {
    return (call['remarks'] != null && 
            call['remarks'].toString().trim().isNotEmpty &&
            call['remarks'] != 'N/A') ||
           (call['client_remarks'] != null && 
            call['client_remarks'].toString().trim().isNotEmpty &&
            call['client_remarks'] != 'N/A');
  }
}
