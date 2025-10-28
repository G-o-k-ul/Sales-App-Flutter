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

  Future<void> _loadFollowups() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    final dataService = Provider.of<DataService>(context, listen: false);

    try {
      final now = DateTime.now();
      final fromDate =
          DateFormat('dd-MMM-yy').format(now.subtract(const Duration(days: 30))).toUpperCase();
      final toDate = DateFormat('dd-MMM-yy').format(now).toUpperCase();

      final List<Map<String, dynamic>> apiData = await dataService.getFollowups(
        fromDate: fromDate,
        toDate: toDate,
      );

      final newFollowups = apiData.map((item) {
        return {
          'client': item['Client'] ?? '',
          'createdOn': item['created on'] ?? item['created_on'] ?? '',
          'description': item['description'] ?? '',
          'priority': item['Priority'] ?? '',
          'followupDate': item['followup date'] ?? item['followup_date'] ?? '',
          'activity': item['followup activity'] ?? item['followup_activity'] ?? '',
          'action': item['followup Action'] ?? item['followup_action'] ?? '',
        };
      }).toList();

      for (var f in newFollowups) {
        if (!followups.any((existing) =>
            getField(existing, 'client').toLowerCase() ==
                getField(f, 'client').toLowerCase() &&
            getField(existing, 'followupDate') == getField(f, 'followupDate') &&
            getField(existing, 'activity').toLowerCase() ==
                getField(f, 'activity').toLowerCase())) {
          followups.insert(0, f);
        }
      }

      setState(() {
        filteredFollowups = List.from(followups);
        isLoading = false;
        lastUpdated = DateTime.now();
        _animationController.forward();
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        hasError = true;
      });
      debugPrint('Error loading follow-ups: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error loading follow-ups: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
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

  void _logout() {
    final dataService = Provider.of<DataService>(context, listen: false);
    dataService.clearSession();
    Navigator.pushReplacementNamed(context, '/login');
  }

  String getField(Map<String, dynamic> item, String key) {
    final value = item[key];
    return (value == null || value.toString().trim().isEmpty) ? 'N/A' : value.toString();
  }

  Color getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'medium':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.blueGrey;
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
    final height = MediaQuery.of(context).size.height;
    final padding = width * 0.04;

    return Scaffold(
      backgroundColor: Color(0xFFE3F2FD), // Pastel Sky Blue background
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
      color: Colors.blue[900], // Deep Royal Blue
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
          GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: Colors.white,
                  content: Text('Are you sure you want to logout?', style: TextStyle(color: Color(0xFF212121))), // Charcoal Gray
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _logout();
                      },
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
            },
            child: CircleAvatar(
              radius: 20,
              backgroundColor: Colors.white,
              child: Icon(Icons.person, color: Colors.blue[900], size: 26),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleSection(double padding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Follow Up',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF212121))), // Charcoal Gray
              Text('Total: ${followups.length} follow-ups',
                  style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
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
        style: TextStyle(color: Color(0xFF212121)), // Charcoal Gray text
        decoration: InputDecoration(
          hintText: 'Search follow-ups...',
          hintStyle: TextStyle(color: Color(0xFF757575)), // Medium Gray
          prefixIcon: Icon(Icons.search, color: Colors.blue[900]),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  Widget _buildFollowupList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadFollowups,
        child: isLoading
            ? Center(child: CircularProgressIndicator(color: Colors.blue[900]))
            : hasError
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text("Failed to load data. Please try again.", 
                            style: TextStyle(color: Color(0xFF212121))), // Charcoal Gray
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: _loadFollowups,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFFB2EBF2), // Pastel Teal
                            foregroundColor: Color(0xFF212121), // Charcoal Gray
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: filteredFollowups.isEmpty
                        ? Center(child: Text('No follow-ups found', style: TextStyle(color: Color(0xFF212121)))) // Charcoal Gray
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredFollowups.length,
                            itemBuilder: (context, index) {
                              final item = filteredFollowups[index];
                              return Card(
                                color: Colors.white, // White card
                                elevation: 2,
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                child: ListTile(
                                  title: Text(getField(item, 'client'),
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: Color(0xFF212121))), // Charcoal Gray
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text('Created: ${getField(item, 'createdOn')}',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Description: ${getField(item, 'description')}',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Priority: ${getField(item, 'priority')}',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: getPriorityColor(getField(item, 'priority')),
                                              fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 2),
                                      Text('Follow-up Date: ${getField(item, 'followupDate')}',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Activity: ${getField(item, 'activity')}',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Action: ${getField(item, 'action')}',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                    ],
                                  ),
                                  trailing: Icon(Icons.schedule, color: Colors.blue[900]),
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
      color: Colors.white, // White footer
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (lastUpdated != null)
            Text(
              'Last updated: ${_dateFormat.format(lastUpdated!)}',
              style: TextStyle(fontSize: width * 0.025, color: Color(0xFF424242)), // Medium Gray
            ),
          Text(
            '© Powered by Fresa Technologies',
            style: TextStyle(fontSize: width * 0.025, color: Color(0xFF424242)), // Medium Gray
          ),
        ],
      ),
    );
  }
}
