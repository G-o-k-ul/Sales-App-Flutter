import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';
import 'dashboard_page.dart' as dashboardPage;

class OutstandingsListPage extends StatefulWidget {
  const OutstandingsListPage({super.key});

  @override
  State<OutstandingsListPage> createState() => _OutstandingsListPageState();
}

class _OutstandingsListPageState extends State<OutstandingsListPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController searchController = TextEditingController();
  Timer? _searchDebounce;
  Timer? _refreshTimer;

  List<Map<String, dynamic>> outstandings = [];
  List<Map<String, dynamic>> filteredOutstandings = [];

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late DataService dataService;

  final NumberFormat currencyFormatter = NumberFormat("#,##0.00", "en_US");
  final DateFormat _dateFormat = DateFormat('dd-MMM HH:mm:ss');
  DateTime? lastUpdated;

  bool isLoading = true;
  bool hasError = false;

  @override
  void initState() {
    super.initState();

    dataService = Provider.of<DataService>(context, listen: false);

    _animationController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(_animationController);

    _loadOutstandings();

    // Auto-refresh every 30 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadOutstandings());
  }

  Future<void> _loadOutstandings() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      hasError = false;
    });

    try {
      final List<Map<String, dynamic>> apiData = await dataService.getOutstandings();

      final newOutstandings = apiData.map((item) {
        // Parse amount safely
        String amountStr = (item['OS Amount'] ?? '0').toString().replaceAll(',', '').trim();
        double amount = double.tryParse(amountStr) ?? 0;

        return {
          'client': item['Client'] ?? 'N/A',
          'amount': amount, // numeric now
          'refId': item['RefID']?.toString() ?? '',
          'status': item['Status'] ?? '',
          'dueDate': item['DueDate'] ?? '',
        };
      }).toList();

      setState(() {
        outstandings = newOutstandings;
        filteredOutstandings = List.from(outstandings);
        isLoading = false;
        lastUpdated = DateTime.now();
        _animationController.forward();
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        hasError = true;
      });
      debugPrint('Error loading outstandings: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error loading outstandings: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterOutstandings(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        filteredOutstandings = outstandings.where((item) {
          return item.values.any(
              (value) => value.toString().toLowerCase().contains(query.toLowerCase()));
        }).toList();
        _animationController.reset();
        _animationController.forward();
      });
    });
  }

  // Updated method - removed dollar symbol
  String _formatAmount(double value) {
    return currencyFormatter.format(value);
  }

  Color getAmountColor(double amount) {
    if (amount > 50000) return Colors.red;
    if (amount > 10000) return Colors.orange;
    return Colors.green;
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
            _buildOutstandingsList(padding, width),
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
                    context,
                    MaterialPageRoute(
                        builder: (_) => const dashboardPage.DashboardPage())),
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

  Widget _buildTitleSection(double padding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Outstandings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF212121))), // Charcoal Gray
              Text('Total: ${outstandings.length} records',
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
        onChanged: _filterOutstandings,
        style: TextStyle(color: Color(0xFF212121)), // Charcoal Gray text
        decoration: InputDecoration(
          hintText: 'Search outstandings...',
          hintStyle: TextStyle(color: Color(0xFF757575)), // Medium Gray
          prefixIcon: Icon(Icons.search, color: Colors.blue[900]),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  Widget _buildOutstandingsList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadOutstandings,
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
                          onPressed: _loadOutstandings,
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
                    child: filteredOutstandings.isEmpty
                        ? Center(child: Text('No outstandings found', style: TextStyle(color: Color(0xFF212121)))) // Charcoal Gray
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredOutstandings.length,
                            itemBuilder: (context, index) {
                              var item = filteredOutstandings[index];
                              double amount = item['amount'] ?? 0;
                              return Card(
                                color: Colors.white, // White card
                                elevation: 2,
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                child: ListTile(
                                  title: Text(item['client'] ?? 'N/A',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: Color(0xFF212121))), // Charcoal Gray
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text('Outstanding Amount: ${_formatAmount(amount)}',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: getAmountColor(amount))),
                                      if ((item['refId'] ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text('Ref ID: ${item['refId']}',
                                            style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      ],
                                      if ((item['status'] ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text('Status: ${item['status']}',
                                            style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      ],
                                      if ((item['dueDate'] ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text('Due Date: ${item['dueDate']}',
                                            style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      ],
                                    ],
                                  ),
                                  trailing: Icon(Icons.account_balance_wallet, color: Colors.blue[900]),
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
