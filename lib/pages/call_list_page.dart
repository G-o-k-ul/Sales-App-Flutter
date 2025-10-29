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
  final DataService dataService;
  const CallListPage({super.key, required this.dataService});

  @override
  State<CallListPage> createState() => _CallListPageState();
}

class _CallListPageState extends State<CallListPage>
    with SingleTickerProviderStateMixin {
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

  final DateFormat _dateFormat = DateFormat('dd-MMM HH:mm:ss');

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation =
        Tween<double>(begin: 0, end: 1).animate(_animationController);

    _setDefaultDateRange();
    _loadCallsFromApi();

    // Auto-refresh every 30 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _loadCallsFromApi(fromDate: fromDate, toDate: toDate);
    });
  }

  void _setDefaultDateRange() {
    fromDate = DateTime(2022, 1, 1);
    toDate = DateTime(2026, 12, 31);
  }

  String _formatForOracle(DateTime date) {
    const months = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
    ];
    final day = date.day.toString().padLeft(2, '0');
    final month = months[date.month - 1];
    final year = date.year.toString().substring(2);
    return '$day-$month-$year';
  }

  Future<void> _loadCallsFromApi({DateTime? fromDate, DateTime? toDate}) async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    try {
      final List<Map<String, dynamic>> messageList =
          await widget.dataService.getCalls(
        fromDate: fromDate != null ? _formatForOracle(fromDate) : null,
        toDate: toDate != null ? _formatForOracle(toDate) : null,
      );

      calls = messageList.map((e) {
        return {
          "ref_id": e['ref_id']?.toString() ?? '',
          "client_name": e['client_name'] ?? 'N/A',
          "address": e['address'] ?? 'N/A',
          "contact_name": e['contact_name'] ?? 'N/A',
          "contact_no": e['contact_no'] ?? 'N/A',
          "call_date": e['call_date'] ?? '',
          "call_activity": e['call_activity'] ?? '',
          "remarks": e['remarks'] ?? '',
          "services": e['services'] ?? '',
          "client_remarks": e['client_remarks'] ?? '',
          "followup_date": e['followup_date'] ?? '',
          "email_to": e['email_to'] ?? '',
          "followup_activity": e['followup_activity'] ?? '',
        };
      }).toList();

      setState(() {
        filteredCalls = List.from(calls);
        isLoading = false;
        lastUpdated = DateTime.now();
        _animationController.forward();
      });
    } catch (e) {
      debugPrint('API Error: $e');
      setState(() {
        isLoading = false;
        hasError = true;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading calls: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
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
                return client.contains(query.toLowerCase()) ||
                    contact.contains(query.toLowerCase()) ||
                    mobile.contains(query.toLowerCase()) ||
                    activity.contains(query.toLowerCase());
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
        builder: (context) => CallEntryPage(dataService: widget.dataService),
      ),
    );

    if (!mounted || newCall == null) return;

    if (newCall['success'] == true) {
      _loadCallsFromApi(fromDate: fromDate, toDate: toDate);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Call created successfully'),
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _openDialer(String phoneNumber) async {
    if (phoneNumber.isEmpty || phoneNumber == 'N/A') {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Phone number is empty')));
      return;
    }
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber);
    if (!await launchUrl(launchUri)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Could not open dialer')));
    }
  }

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return '';
    try {
      final date = DateTime.parse(dateStr).toLocal();
      return '${date.day.toString().padLeft(2, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.year}';
    } catch (_) {
      return dateStr;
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
                onPressed: () => Navigator.pushReplacement(
                    context, MaterialPageRoute(builder: (_) => const DashboardPage())),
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
              const Text('Call List',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary)),
              Text('Total: ${calls.length} calls',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
          hintText: 'Search by Client / Contact / Mobile / Activity',
          hintStyle: const TextStyle(color: AppColors.textSecondary),
          prefixIcon: const Icon(Icons.search, color: AppColors.primary),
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
        ),
      ),
    );
  }

  Widget _buildCallList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: () => _loadCallsFromApi(fromDate: fromDate, toDate: toDate),
        color: AppColors.primary,
        child: isLoading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : hasError
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text("Failed to load data. Please try again.",
                            style: TextStyle(color: AppColors.textPrimary)),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: () => _loadCallsFromApi(
                              fromDate: fromDate, toDate: toDate),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: filteredCalls.isEmpty
                        ? const Center(
                            child: Text('No calls found',
                                style: TextStyle(color: AppColors.textPrimary)))
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredCalls.length,
                            itemBuilder: (context, index) {
                              final call = filteredCalls[index];
                              return Card(
                                color: Colors.white,
                                elevation: 2,
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: AppColors.cardBorder.withOpacity(0.3)),
                                ),
                                child: ListTile(
                                  title: Text(
                                      '${call['client_name']} - ${call['contact_name']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: AppColors.textPrimary)),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text(
                                          'Activity: ${call['call_activity']}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary)),
                                      const SizedBox(height: 2),
                                      Text(
                                          'Mobile: ${call['contact_no']}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary)),
                                      const SizedBox(height: 2),
                                      Text(
                                          'Date: ${_formatDate(call['call_date'])}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary)),
                                    ],
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.call, color: AppColors.success),
                                    onPressed: () => _openDialer(call['contact_no']),
                                  ),
                                  onTap: () => _showCallDetailsBottomSheet(context, call),
                                ),
                              );
                            },
                          ),
                  ),
      ),
    );
  }

  Widget _buildFooter(double width) {
    return Container(
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (lastUpdated != null)
            Text(
              'Last updated: ${_dateFormat.format(lastUpdated!)}',
              style: TextStyle(
                  fontSize: width * 0.025, color: AppColors.textSecondary),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.copyright_rounded, color: Colors.grey[600], size: 14),
              const SizedBox(width: 8),
              Text(
                'Powered by Fresa Technologies',
                style: TextStyle(
                    fontSize: width * 0.025, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Updated Bottom Sheet with Fixed Client Name Header
  void _showCallDetailsBottomSheet(
      BuildContext context, Map<String, dynamic> call) {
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
            initialChildSize: 0.6,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  children: [
                    // Fixed Header with close button
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Call Details',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Fixed Client Name Header (stays in place while scrolling)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border(
                          bottom: BorderSide(color: AppColors.cardBorder, width: 1),
                        ),
                      ),
                      child: Text(
                        call['client_name'] ?? 'N/A',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    
                    // Scrollable content area
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Details
                            _infoRow('Ref ID', call['ref_id']),
                            _infoRow('Contact Name', call['contact_name']),
                            _infoRow('Mobile', call['contact_no']),
                            _infoRow('Activity', call['call_activity']),
                            _infoRow('Address', call['address']),
                            _infoRow('Call Date', _formatDate(call['call_date'] ?? '')),
                            _infoRow('Follow-up Date', call['followup_date']),
                            _infoRow('Remarks', call['remarks']),
                            _infoRow('Client Remarks', call['client_remarks']),
                            _infoRow('Follow-up Activity', call['followup_activity']),
                            _infoRow('Services', call['services']),
                            _infoRow('Email To', call['email_to']),
                            const SizedBox(height: 20),
                          ],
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

  Widget _infoRow(String label, dynamic value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background.withOpacity(0.3),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.cardBorder.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              "$label:",
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              (value == null || value.toString().trim().isEmpty)
                  ? '-'
                  : value.toString(),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
