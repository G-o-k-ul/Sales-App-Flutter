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

  // ✅ FIXED: Updated to use exact Postman date format
  Future<void> _loadFollowups() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    final dataService = Provider.of<DataService>(context, listen: false);

    try {
      // ✅ FIXED: Use exact Postman date format instead of ISO
      const fromDate = '01-SEP-25';  // Exact format from your Postman
      const toDate = '31-OCT-25';    // Exact format from your Postman

      debugPrint('=== FOLLOWUP PAGE LOAD ===');
      debugPrint('From Date: $fromDate');
      debugPrint('To Date: $toDate');
      debugPrint('=========================');

      // Get followups using the DataService method (same as DashboardPage)
      final List<Map<String, dynamic>> apiData = await dataService.getFollowups(
        fromDate: fromDate,
        toDate: toDate,
      );

      debugPrint('=== API RESPONSE RECEIVED ===');
      debugPrint('Total items received: ${apiData.length}');
      
      if (apiData.isNotEmpty) {
        debugPrint('First item keys: ${apiData.first.keys.toList()}');
        debugPrint('First item: ${apiData.first}');
      }
      debugPrint('============================');

      // ✅ Keep API structure exactly as received (same as DashboardPage)
      final newFollowups = apiData.map((item) {
        debugPrint('=== PROCESSING API ITEM ===');
        debugPrint('Original item: $item');
        
        // ✅ Don't remap keys - use API response structure directly
        final processedItem = {
          'Client': item['Client'] ?? 'Unknown Client',                    // Keep original API key
          'created on': _formatApiDate(item['created on']?.toString() ?? ''), 
          'description': item['description'] ?? 'No description',
          'Priority': item['Priority'] ?? 'N/A',                         // Keep original API key
          'followup date': item['followup date'] ?? '',                   // Keep original API key
          'followup activity': item['followup activity'] ?? 'No activity', // Keep original API key
          'followup Action': item['followup Action'] ?? 'No action',      // Keep original API key
          'background_color': item['background_color'] ?? '#795548',
        };
        
        debugPrint('Processed item: $processedItem');
        debugPrint('===========================');
        
        return processedItem;
      }).toList();

      setState(() {
        followups = newFollowups;
        filteredFollowups = List.from(followups);
        isLoading = false;
        hasError = false;
        lastUpdated = DateTime.now();
        _animationController.reset();
        _animationController.forward();
      });

      debugPrint('=== FINAL UI STATE ===');
      debugPrint('Total followups in UI: ${followups.length}');
      debugPrint('Filtered count: ${filteredFollowups.length}');
      if (followups.isNotEmpty) {
        debugPrint('Sample followup for UI: ${followups.first}');
      }
      debugPrint('=====================');

    } catch (e) {
      setState(() {
        isLoading = false;
        hasError = true;
      });
      debugPrint('Error loading follow-ups: $e');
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

  // Helper method to format API dates for display
  String _formatApiDate(String apiDate) {
    if (apiDate.isEmpty || apiDate == 'null') return 'N/A';
    
    try {
      // Handle ISO format from API like "2025-09-29T00:00:00"
      if (apiDate.contains('T')) {
        final date = DateTime.parse(apiDate);
        return DateFormat('dd-MMM-yy HH:mm').format(date);
      }
      // Handle other formats
      return apiDate;
    } catch (e) {
      debugPrint('Date formatting error for $apiDate: $e');
      return apiDate;
    }
  }

  // Helper method to format followup date for better display
  String _formatFollowupDate(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'null') return 'Not set';
    
    try {
      // Handle DD-MMM-YY format from API like "28-SEP-25"
      if (followupDate.contains('-') && followupDate.length <= 10) {
        return followupDate; // Already in good format
      }
      return followupDate;
    } catch (e) {
      return followupDate;
    }
  }

  void _filterFollowups(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      final q = query.trim().toLowerCase();
      setState(() {
        filteredFollowups = followups.where((item) {
          return item.values.any((value) => 
            value.toString().toLowerCase().contains(q));
        }).toList();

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
      case 'n/a':
        return Colors.blueGrey;
      default:
        return Colors.blueGrey;
    }
  }

  // Helper method to determine if followup is overdue
  bool _isOverdue(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'N/A') return false;
    
    try {
      // Parse DD-MMM-YY format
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
        final followupDateTime = DateTime(fullYear, month, day);
        
        return followupDateTime.isBefore(DateTime.now());
      }
      return false;
    } catch (e) {
      return false;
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
      backgroundColor: const Color(0xFFE3F2FD), // Pastel Sky Blue background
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

  // ✅ UPDATED: Title aligned to left corner (exactly like your example)
  Widget _buildTitleSection(double padding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Align(
        alignment: Alignment.centerLeft,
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
            Text(
              'Total: ${followups.length} follow-up${followups.length != 1 ? 's' : ''}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF757575)),
            ),
          ],
        ),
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
          hintText: 'Search by client, description, or activity...',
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
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
                    CircularProgressIndicator(color: Colors.blue[900]),
                    const SizedBox(height: 16),
                    const Text(
                      'Loading follow-ups...',
                      style: TextStyle(
                        color: Color(0xFF757575),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              )
            : hasError
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.red[400],
                        ),
                        const SizedBox(height: 16),
                        const Text("Failed to load follow-ups", 
                            style: TextStyle(
                              color: Color(0xFF212121),
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            )),
                        const SizedBox(height: 8),
                        const Text("Please check your connection and try again", 
                            style: TextStyle(
                              color: Color(0xFF757575),
                              fontSize: 14,
                            )),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadFollowups,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue[900],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: filteredFollowups.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredFollowups.length,
                            itemBuilder: (context, index) {
                              final item = filteredFollowups[index];
                              return _buildFollowupCard(item);
                            },
                          ),
                  ),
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
          const SizedBox(height: 16),
          if (searchController.text.isNotEmpty)
            ElevatedButton(
              onPressed: () {
                searchController.clear();
                _filterFollowups('');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[900],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Clear Search'),
            )
          else
            ElevatedButton(
              onPressed: _loadFollowups,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[900],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text('Refresh'),
            ),
        ],
      ),
    );
  }

  Widget _buildFollowupCard(Map<String, dynamic> item) {
    // ✅ FIXED: Use original API field names (same as DashboardPage)
    final priority = getField(item, 'Priority');                    // Fixed: was 'priority'
    final followupDate = getField(item, 'followup date');          // Fixed: was 'followupDate'
    final isHighPriority = priority.toLowerCase() == 'high';
    final isOverdue = _isOverdue(followupDate);
    final client = getField(item, 'Client');                       // Fixed: was 'client'
    
    return Card(
      color: Colors.white,
      elevation: isHighPriority || isOverdue ? 4 : 2,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isOverdue 
          ? const BorderSide(color: Colors.red, width: 2)
          : isHighPriority 
            ? BorderSide(color: Colors.orange, width: 1)
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        title: Row(
          children: [
            Expanded(
              child: Text(
                client,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: Color(0xFF212121),
                ),
              ),
            ),
            if (isOverdue)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'OVERDUE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.red[700],
                  ),
                ),
              )
            else if (isHighPriority)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'HIGH',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[700],
                  ),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            _buildInfoRow(Icons.calendar_today, 'Follow-up Date', _formatFollowupDate(followupDate)),
            const SizedBox(height: 4),
            _buildInfoRow(Icons.description, 'Description', getField(item, 'description')),
            const SizedBox(height: 4),
            // ✅ FIXED: Use original API field names
            _buildInfoRow(Icons.work_outline, 'Activity', getField(item, 'followup activity')),      // Fixed: was 'activity'
            const SizedBox(height: 4),
            _buildInfoRow(Icons.assignment, 'Action', getField(item, 'followup Action')),            // Fixed: was 'action'
            const SizedBox(height: 4),
            _buildInfoRow(Icons.access_time, 'Created', getField(item, 'created on')),               // Fixed: was 'createdOn'
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.flag, size: 14, color: Color(0xFF757575)),
                const SizedBox(width: 8),
                const Text(
                  'Priority: ',
                  style: TextStyle(fontSize: 12, color: Color(0xFF757575)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: getPriorityColor(priority).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    priority.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      color: getPriorityColor(priority),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isOverdue 
              ? Colors.red[50] 
              : isHighPriority 
                ? Colors.orange[50] 
                : Colors.blue[50],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isOverdue 
              ? Icons.warning 
              : isHighPriority 
                ? Icons.priority_high 
                : Icons.schedule,
            color: isOverdue 
              ? Colors.red[700] 
              : isHighPriority 
                ? Colors.orange[700] 
                : Colors.blue[900],
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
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
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }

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
                const Icon(Icons.update, size: 16, color: Color(0xFF757575)),
                const SizedBox(width: 4),
                Text(
                  'Last updated: ${_dateFormat.format(lastUpdated!)}',
                  style: TextStyle(fontSize: width * 0.025, color: const Color(0xFF757575)),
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
