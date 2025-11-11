import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';
import 'dashboard_page.dart';

class FollowupListPage extends StatefulWidget {
  const FollowupListPage({super.key});

  @override
  State<FollowupListPage> createState() => _FollowupListPageState();
}

class _FollowupListPageState extends State<FollowupListPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController searchController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _refreshTimer;

  List<Map<String, dynamic>> followups = [];
  List<Map<String, dynamic>> filteredFollowups = [];

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final DateFormat _dateFormat = DateFormat('dd-MMM HH:mm:ss');
  final DateFormat _displayDateFormat = DateFormat('dd-MMM-yy');

  bool isLoading = true;
  bool hasError = false;
  DateTime? lastUpdated;

  @override
  void initState() {
    super.initState();

    _animationController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(_animationController);

    _loadFollowups();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadFollowups());
  }

  /// *** FIXED: Use static date range matching DataService ***
  Future<void> _loadFollowups() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    final dataService = Provider.of<DataService>(context, listen: false);

    try {
      // *** FIXED: Use same static date range as DataService (01-JAN-22 to 31-DEC-27) ***
      const fromDate = '01-JAN-22';
      const toDate = '31-DEC-27';

      debugPrint('=== FOLLOWUP PAGE LOAD (FIXED) ===');
      debugPrint('From Date: $fromDate (Static Range)');
      debugPrint('To Date: $toDate (Static Range)');
      debugPrint('Matching DataService date range');
      debugPrint('=====================================');

      // *** UPDATED: Use the enhanced getFollowupData method from DataService ***
      final List<Map<String, dynamic>> transformedFollowups = await dataService.getFollowupData(
        forceRefresh: true, // Force refresh to get latest data
      );

      debugPrint('=== ENHANCED FOLLOWUP DATA ===');
      debugPrint('Total followups received: ${transformedFollowups.length}');
      if (transformedFollowups.isNotEmpty) {
        debugPrint('Sample followup structure:');
        final sample = transformedFollowups.first;
        debugPrint('  Client: ${sample['clientName']}');
        debugPrint('  Original Date: ${sample['originalDate']}');
        debugPrint('  Converted Date: ${sample['date']}');
        debugPrint('  Activity: ${sample['activity']}');
        debugPrint('  Action: ${sample['action']}');
      }
      debugPrint('=============================');

      // *** UPDATED: Process the transformed data for UI display ***
      final processedFollowups = transformedFollowups.map((item) {
        return _processTransformedFollowupItem(item);
      }).toList();

      // Sort by followup date (overdue first, then by date)
      processedFollowups.sort((a, b) {
        final aOverdue = _isOverdue(a['followup date']?.toString() ?? '');
        final bOverdue = _isOverdue(b['followup date']?.toString() ?? '');
        
        if (aOverdue && !bOverdue) return -1;
        if (!aOverdue && bOverdue) return 1;
        
        // If both are overdue or both are not, sort by followup date
        return _compareFollowupDates(a['followup date']?.toString() ?? '', b['followup date']?.toString() ?? '');
      });

      setState(() {
        followups = processedFollowups;
        filteredFollowups = List.from(followups);
        isLoading = false;
        hasError = false;
        lastUpdated = DateTime.now();
        _animationController.reset();
        _animationController.forward();
      });

      debugPrint('=== FINAL UI STATE (ENHANCED) ===');
      debugPrint('Total followups in UI: ${followups.length}');
      debugPrint('Filtered count: ${filteredFollowups.length}');
      debugPrint('Data source: Enhanced DataService.getFollowupData()');
      debugPrint('Date range: Static (01-JAN-22 to 31-DEC-27)');
      debugPrint('================================');

    } catch (e, stackTrace) {
      debugPrint('=== ERROR LOADING FOLLOWUPS ===');
      debugPrint('Error: $e');
      debugPrint('Stack trace: $stackTrace');
      debugPrint('==============================');
      
      setState(() {
        isLoading = false;
        hasError = true;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error loading follow-ups: ${e.toString()}"),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _loadFollowups,
            ),
          ),
        );
      }
    }
  }

  /// *** NEW: Process transformed followup items from DataService ***
  Map<String, dynamic> _processTransformedFollowupItem(Map<String, dynamic> item) {
    return {
      'Client': item['clientName'] ?? 'Unknown Client',
      'created on': _formatApiDate(item['createdOn']?.toString() ?? ''),
      'description': item['remarks'] ?? 'No description',
      'Priority': item['priority'] ?? 'N/A',
      'followup date': item['originalDate'] ?? '', // Use original date format for parsing
      'background_color': item['backgroundColor'] ?? '#795548',
      'followup activity': item['activity'] ?? 'No activity',
      'followup Action': item['action'] ?? 'No action',
      // Store the enhanced item for detail view
      '_enhanced': item,
    };
  }

  /// *** FALLBACK: Extract followup data from raw API response (if needed) ***
  List<Map<String, dynamic>> _extractFollowupData(dynamic rawResponse) {
    if (rawResponse == null) {
      debugPrint('Response is null');
      return [];
    }

    // Handle direct array response
    if (rawResponse is List) {
      debugPrint('Direct array response with ${rawResponse.length} items');
      return List<Map<String, dynamic>>.from(rawResponse);
    }

    // Handle object response with 'message' key
    if (rawResponse is Map<String, dynamic>) {
      debugPrint('Object response with keys: ${rawResponse.keys.toList()}');
      
      if (rawResponse.containsKey('message')) {
        final messageData = rawResponse['message'];
        debugPrint('Message data type: ${messageData.runtimeType}');
        
        if (messageData is List) {
          debugPrint('Message contains ${messageData.length} followup items');
          return List<Map<String, dynamic>>.from(messageData);
        } else if (messageData is Map<String, dynamic>) {
          debugPrint('Message contains single followup item');
          return [messageData];
        }
      }
      
      // If no 'message' key, check for other common keys
      final possibleKeys = ['data', 'items', 'followups', 'results'];
      for (String key in possibleKeys) {
        if (rawResponse.containsKey(key) && rawResponse[key] is List) {
          debugPrint('Found followup data in key: $key');
          return List<Map<String, dynamic>>.from(rawResponse[key]);
        }
      }
      
      // If no array found, treat the entire response as a single item
      debugPrint('No array found, treating entire response as single followup');
      return [rawResponse];
    }

    debugPrint('Unexpected response type: ${rawResponse.runtimeType}');
    return [];
  }

  /// *** FALLBACK: Process individual followup items (if needed) ***
  Map<String, dynamic> _processFollowupItem(Map<String, dynamic> item) {
    return {
      'Client': _getFieldValue(item, 'Client', 'Unknown Client'),
      'created on': _formatApiDate(_getFieldValue(item, 'created on', '')),
      'description': _getFieldValue(item, 'description', 'No description'),
      'Priority': _getFieldValue(item, 'Priority', 'N/A'),
      'followup date': _getFieldValue(item, 'followup date', ''),
      'background_color': _getFieldValue(item, 'background_color', '#795548'),
      'followup activity': _getFieldValue(item, 'followup activity', 'No activity'),
      'followup Action': _getFieldValue(item, 'followup Action', 'No action'),
      // Store original item for detail view
      '_original': item,
    };
  }

  /// Gets field value with fallback to default
  String _getFieldValue(Map<String, dynamic> item, String key, String defaultValue) {
    final value = item[key];
    if (value == null || value.toString().trim().isEmpty || value.toString() == 'null') {
      return defaultValue;
    }
    return value.toString();
  }

  /// Compares two followup dates for sorting
  int _compareFollowupDates(String dateA, String dateB) {
    try {
      final parsedA = _parseFollowupDate(dateA);
      final parsedB = _parseFollowupDate(dateB);
      
      if (parsedA == null && parsedB == null) return 0;
      if (parsedA == null) return 1;
      if (parsedB == null) return -1;
      
      return parsedA.compareTo(parsedB);
    } catch (e) {
      return 0;
    }
  }

  /// Parses followup date string to DateTime
  DateTime? _parseFollowupDate(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'N/A') return null;
    
    try {
      final parts = followupDate.split('-');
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
    } catch (e) {
      debugPrint('Error parsing followup date: $followupDate, error: $e');
    }
    return null;
  }

  String _formatApiDate(String apiDate) {
    if (apiDate.isEmpty || apiDate == 'null' || apiDate == 'N/A') return 'N/A';
    
    try {
      if (apiDate.contains('T')) {
        final date = DateTime.parse(apiDate);
        return DateFormat('dd-MMM-yy HH:mm').format(date);
      }
      return apiDate;
    } catch (e) {
      debugPrint('Date formatting error for $apiDate: $e');
      return apiDate;
    }
  }

  String _formatFollowupDate(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'null' || followupDate == 'N/A') return 'Not set';
    return followupDate;
  }

  void _filterFollowups(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      final q = query.trim().toLowerCase();
      setState(() {
        if (q.isEmpty) {
          filteredFollowups = List.from(followups);
        } else {
          filteredFollowups = followups.where((item) {
            final client = item['Client']?.toString().toLowerCase() ?? '';
            final description = item['description']?.toString().toLowerCase() ?? '';
            final activity = item['followup activity']?.toString().toLowerCase() ?? '';
            final action = item['followup Action']?.toString().toLowerCase() ?? '';
            final priority = item['Priority']?.toString().toLowerCase() ?? '';
            
            return client.contains(q) || 
                   description.contains(q) || 
                   activity.contains(q) || 
                   action.contains(q) ||
                   priority.contains(q);
          }).toList();
        }
        _animationController.reset();
        _animationController.forward();
      });
    });
  }

  void _logout(BuildContext context) {
    final dataService = Provider.of<DataService>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Logout',
          style: TextStyle(color: Color(0xFF212121), fontWeight: FontWeight.bold)
        ),
        content: const Text(
          'Are you sure you want to logout?', 
          style: TextStyle(color: Colors.black87, fontSize: 16)
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context), 
            child: const Text(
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
              backgroundColor: const Color(0xFFE53935),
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

  String getField(Map<String, dynamic> item, String key) {
    final value = item[key];
    if (value == null || value.toString().trim().isEmpty || value.toString() == 'null') {
      return 'N/A';
    }
    return value.toString();
  }

  Color getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.green;
      case 'critical':
        return Colors.red[900]!;
      case 'urgent':
        return Colors.deepOrange;
      case 'n/a':
        return Colors.blueGrey;
      default:
        return Colors.blueGrey;
    }
  }

  bool _isOverdue(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'N/A' || followupDate == 'Not set') return false;
    
    final parsedDate = _parseFollowupDate(followupDate);
    if (parsedDate == null) return false;
    
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final followupDay = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
    
    return followupDay.isBefore(today);
  }

  bool _isDueToday(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'N/A' || followupDate == 'Not set') return false;
    
    final parsedDate = _parseFollowupDate(followupDate);
    if (parsedDate == null) return false;
    
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final followupDay = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
    
    return followupDay.isAtSameMomentAs(today);
  }

  int _getDaysUntilFollowup(String followupDate) {
    final parsedDate = _parseFollowupDate(followupDate);
    if (parsedDate == null) return 0;
    
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final followupDay = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
    
    return followupDay.difference(today).inDays;
  }

  /// *** UPDATED: Enhanced followup details dialog ***
  void _showFollowupDetails(Map<String, dynamic> item) {
    // Use enhanced data if available, otherwise fall back to original
    final enhancedItem = item['_enhanced'] as Map<String, dynamic>? ?? {};
    final originalItem = item['_original'] as Map<String, dynamic>? ?? item;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Expanded(
              child: Text(
                getField(item, 'Client'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF212121),
                ),
              ),
            ),
            if (_isOverdue(getField(item, 'followup date')))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'OVERDUE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              )
            else if (_isDueToday(getField(item, 'followup date')))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'DUE TODAY',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Client', getField(item, 'Client')),
              _buildDetailRow('Follow-up Date', _formatFollowupDate(getField(item, 'followup date'))),
              _buildDetailRow('Priority', getField(item, 'Priority')),
              _buildDetailRow('Description', getField(item, 'description')),
              _buildDetailRow('Activity', getField(item, 'followup activity')),
              _buildDetailRow('Action', getField(item, 'followup Action')),
              _buildDetailRow('Created On', getField(item, 'created on')),
              
              // *** ENHANCED: Show additional fields from enhanced data ***
              if (enhancedItem.isNotEmpty) ...[
                const Divider(thickness: 1, color: Color(0xFFE0E0E0)),
                const Text(
                  'Enhanced Data',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF757575),
                  ),
                ),
                const SizedBox(height: 8),
                if (enhancedItem['type'] != null)
                  _buildDetailRow('Type', enhancedItem['type'].toString()),
                if (enhancedItem['status'] != null)
                  _buildDetailRow('Status', enhancedItem['status'].toString()),
                if (enhancedItem['time'] != null)
                  _buildDetailRow('Time', enhancedItem['time'].toString()),
              ],
              
              // Show any additional fields from the original response
              ...originalItem.entries
                  .where((entry) => ![
                        'Client', 'followup date', 'Priority', 'description',
                        'followup activity', 'followup Action', 'created on', 
                        'background_color', '_original', '_enhanced'
                      ].contains(entry.key))
                  .map((entry) => _buildDetailRow(
                      _formatFieldName(entry.key), 
                      entry.value?.toString() ?? 'N/A'
                    ))
                  .toList(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: TextStyle(color: Colors.blue[900]),
            ),
          ),
        ],
      ),
    );
  }

  String _formatFieldName(String fieldName) {
    return fieldName
        .split('_')
        .map((word) => word.isNotEmpty ? '${word[0].toUpperCase()}${word.substring(1)}' : '')
        .join(' ');
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF757575),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF212121),
            ),
          ),
          const Divider(height: 16, thickness: 0.5),
        ],
      ),
    );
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
      backgroundColor: const Color(0xFFE3F2FD), 
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(width, padding),
            _buildTitleSection(padding),
            _buildSearchField(padding),
            const SizedBox(height: 8),
            _buildFollowupList(padding, width),
            _buildFooter(width),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(double width, double padding) {
    return Container(
      color: Colors.blue[900],
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () => Navigator.pushReplacement(
                    context, MaterialPageRoute(builder: (_) => const DashboardPage())),
              ),
              Image.asset(
                'assets/logo.png',
                width: width * 0.08,
                height: width * 0.08,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.image_not_supported, color: Colors.white, size: 30),
              ),
              SizedBox(width: width * 0.02),
              const Text('FRESA SALES',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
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

  /// *** ENHANCED: Title section with better statistics ***
  Widget _buildTitleSection(double padding) {
    final overdueCount = followups.where((item) => _isOverdue(item['followup date']?.toString() ?? '')).length;
    final dueTodayCount = followups.where((item) => _isDueToday(item['followup date']?.toString() ?? '')).length;
    final upcomingCount = followups.where((item) {
      final daysUntil = _getDaysUntilFollowup(item['followup date']?.toString() ?? '');
      return daysUntil > 0 && daysUntil <= 7;
    }).length;
    
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Follow-up',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF212121),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total: ${followups.length} | Overdue: $overdueCount | Today: $dueTodayCount | Upcoming: $upcomingCount',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF757575)),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (lastUpdated != null)
                  Text(
                    'Last updated: ${DateFormat('HH:mm:ss').format(lastUpdated!)}',
                    style: const TextStyle(fontSize: 10, color: Color(0xFF9E9E9E)),
                  ),
              ],
            ),
          ),
          Column(
            children: [
              IconButton(
                onPressed: _loadFollowups,
                icon: Icon(
                  Icons.refresh,
                  color: Colors.blue[900],
                ),
                tooltip: 'Refresh',
              ),
              if (isLoading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    color: Colors.blue[900],
                    strokeWidth: 2,
                  ),
                ),
            ],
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
        onChanged: _filterFollowups,
        style: const TextStyle(color: Color(0xFF212121)),
        decoration: InputDecoration(
          hintText: 'Search by client, description, activity...',
          hintStyle: const TextStyle(color: Color(0xFF757575)),
          prefixIcon: Icon(Icons.search, color: Colors.blue[900]),
          suffixIcon: searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Color(0xFF757575)),
                  onPressed: () {
                    searchController.clear();
                    _filterFollowups('');
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.blue[900]!),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        ),
      ),
    );
  }

  Widget _buildFollowupList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadFollowups,
        color: Colors.blue[900],
        child: isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      color: Colors.blue[900],
                      strokeWidth: 3,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Loading follow-ups...',
                      style: TextStyle(
                        color: Color(0xFF757575),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Using enhanced DataService',
                      style: TextStyle(
                        color: Color(0xFF9E9E9E),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              )
            : hasError
                ? _buildErrorState()
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: filteredFollowups.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredFollowups.length,
                            itemBuilder: (context, index) {
                              final item = filteredFollowups[index];
                              return _buildFollowupCard(item, index);
                            },
                          ),
                  ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red[400],
          ),
          const SizedBox(height: 16),
          const Text(
            "Failed to load follow-ups", 
            style: TextStyle(
              color: Color(0xFF212121),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            )
          ),
          const SizedBox(height: 8),
          const Text(
            "Check connection and try again", 
            style: TextStyle(
              color: Color(0xFF757575),
              fontSize: 14,
            )
          ),
          const SizedBox(height: 8),
          const Text(
            "Using static date range: 01-JAN-22 to 31-DEC-27", 
            style: TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 12,
            )
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadFollowups,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue[900],
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            searchController.text.isNotEmpty ? Icons.search_off : Icons.schedule,
            size: 64,
            color: const Color(0xFF757575),
          ),
          const SizedBox(height: 16),
          Text(
            searchController.text.isNotEmpty 
              ? 'No follow-ups match your search'
              : 'No pending follow-ups found',
            style: const TextStyle(
              color: Color(0xFF212121),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            searchController.text.isNotEmpty 
              ? 'Try adjusting your search terms'
              : 'All caught up! Great work.',
            style: const TextStyle(
              color: Color(0xFF757575),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Date range: 01-JAN-22 to 31-DEC-27 (Static)',
            style: TextStyle(
              color: Color(0xFF9E9E9E),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: searchController.text.isNotEmpty 
              ? () {
                  searchController.clear();
                  _filterFollowups('');
                }
              : _loadFollowups,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue[900],
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(searchController.text.isNotEmpty ? 'Clear Search' : 'Refresh'),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowupCard(Map<String, dynamic> item, int index) {
    final priority = getField(item, 'Priority');                   
    final followupDate = getField(item, 'followup date');       
    final client = getField(item, 'Client');
    final description = getField(item, 'description');
    final activity = getField(item, 'followup activity');
    final action = getField(item, 'followup Action');
    
    final isOverdue = _isOverdue(followupDate);
    final isDueToday = _isDueToday(followupDate);
    final daysUntil = _getDaysUntilFollowup(followupDate);
    
    Color cardBorderColor = Colors.transparent;
    Color statusColor = Colors.blue[900]!;
    String statusText = '';
    
    if (isOverdue) {
      cardBorderColor = Colors.red;
      statusColor = Colors.red;
      statusText = 'OVERDUE';
    } else if (isDueToday) {
      cardBorderColor = Colors.orange;
      statusColor = Colors.orange;
      statusText = 'DUE TODAY';
    } else if (daysUntil <= 3 && daysUntil > 0) {
      cardBorderColor = Colors.amber;
      statusColor = Colors.amber[700]!;
      statusText = 'DUE SOON';
    }
    
    return Card(
      color: Colors.white,
      elevation: isOverdue || isDueToday ? 6 : 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: cardBorderColor != Colors.transparent 
          ? BorderSide(color: cardBorderColor, width: 2)
          : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => _showFollowupDetails(item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          client,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF212121),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF757575),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (statusText.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        statusText,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0xFFE0E0E0)),
              const SizedBox(height: 12),
              
              // Details rows
              _buildInfoRow(Icons.calendar_today, 'Follow-up Date', _formatFollowupDate(followupDate)),
              const SizedBox(height: 8),
              _buildInfoRow(Icons.work_outline, 'Activity', activity),
              const SizedBox(height: 8),
              _buildInfoRow(Icons.assignment, 'Action', action),
              const SizedBox(height: 8),
              _buildInfoRow(Icons.access_time, 'Created', getField(item, 'created on')),
              
              const SizedBox(height: 12),
              
              // Footer row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flag, size: 14, color: Color(0xFF757575)),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: getPriorityColor(priority).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          priority.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            color: getPriorityColor(priority),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      // *** ENHANCED: Show days until/overdue indicator ***
                      if (isOverdue)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${(-daysUntil)} days ago',
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.red,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      else if (isDueToday)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Today',
                            style: TextStyle(
                              fontSize: 9,
                              color: Colors.orange,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      else if (daysUntil > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'In $daysUntil day${daysUntil > 1 ? 's' : ''}',
                            style: const TextStyle(
                              fontSize: 9,
                              color: Colors.blue,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          Icons.touch_app,
                          color: statusColor,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    // Truncate long values for card display
    String displayValue = value.length > 40 ? '${value.substring(0, 40)}...' : value;
    
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF757575)),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 12, color: Color(0xFF757575)),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                TextSpan(
                  text: displayValue,
                  style: const TextStyle(color: Color(0xFF212121)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// *** ENHANCED: Footer with better information ***
  Widget _buildFooter(double width) {
    return Container(
      color: Colors.white, 
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Column(
        children: [
          if (lastUpdated != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.update, size: 14, color: Color(0xFF757575)),
                const SizedBox(width: 4),
                Text(
                  'Last updated: ${_dateFormat.format(lastUpdated!)}',
                  style: TextStyle(fontSize: width * 0.025, color: const Color(0xFF757575)),
                ),
              ],
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.date_range, size: 12, color: Color(0xFF9E9E9E)),
              const SizedBox(width: 4),
              Text(
                'Date Range: 01-JAN-22 to 31-DEC-27',
                style: TextStyle(
                  fontSize: width * 0.02,
                  color: const Color(0xFF9E9E9E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '© Powered by Fresa Technologies',
            style: TextStyle(
              fontSize: width * 0.025,
              color: const Color(0xFF424242),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
