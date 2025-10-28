import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';
import 'client_create_page.dart';
import 'dashboard_page.dart';
import 'package:intl/intl.dart';

class ClientListPage extends StatefulWidget {
  final DataService dataService;

  const ClientListPage({super.key, required this.dataService});

  @override
  State<ClientListPage> createState() => _ClientListPageState();
}

class _ClientListPageState extends State<ClientListPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController searchController = TextEditingController();
  List<Map<String, dynamic>> clients = [];
  List<Map<String, dynamic>> filteredClients = [];
  bool isLoading = true;
  bool hasError = false;
  DateTime? lastUpdated;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  Timer? _refreshTimer;
  Timer? _searchDebounce;

  final DateFormat _dateFormat = DateFormat('dd-MMM HH:mm:ss');

  @override
  void initState() {
    super.initState();

    _animationController =
        AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(_animationController);

    _loadClients();

    // Auto refresh every 30 seconds
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) => _loadClients());
  }

  Future<void> _loadClients() async {
    if (!mounted) return;

    final dataService = widget.dataService;

    // Ensure session/user_id is loaded
    await dataService.loadSession();

    setState(() {
      isLoading = true;
      hasError = false;
    });

    try {
      final apiData = await dataService.getClients();

      final newClients = apiData.map((item) {
        // Handle both possible field names and null values
        String country = '';
        String city = '';

        // Get country - check both possible field names
        if (item['Country'] != null && item['Country'].toString().toLowerCase() != 'null') {
          country = item['Country'].toString();
        } else if (item['country'] != null && item['country'].toString().toLowerCase() != 'null') {
          country = item['country'].toString();
        } else {
          country = '';
        }

        // Get city - check both possible field names
        if (item['city'] != null && item['city'].toString().toLowerCase() != 'null') {
          city = item['city'].toString();
        } else if (item['City'] != null && item['City'].toString().toLowerCase() != 'null') {
          city = item['City'].toString();
        } else {
          city = '';
        }

        return {
          'client': item['Client']?.toString() ?? 'N/A',
          'country': country,
          'city': city,
          'refID': item['Ref_id']?.toString() ?? 'N/A',
          'contact': item['ContactName']?.toString() ?? item['Contact_Person']?.toString() ?? 'N/A',
          'mobile': item['Mobile']?.toString() ?? 'N/A',
        };
      }).toList();

      setState(() {
        clients = newClients;
        filteredClients = List.from(clients);
        isLoading = false;
        lastUpdated = DateTime.now();
        _animationController.forward();
      });

      // Debug: Print some sample data
      debugPrint('=== CLIENT LIST DEBUG ===');
      debugPrint('Total clients loaded: ${clients.length}');
      if (clients.isNotEmpty) {
        debugPrint('Sample client data:');
        for (int i = 0; i < (clients.length > 3 ? 3 : clients.length); i++) {
          var client = clients[i];
          debugPrint('Client ${i + 1}: ${client['client']}, Country: ${client['country']}, City: ${client['city']}');
        }
      }
      debugPrint('========================');

    } catch (e) {
      setState(() {
        isLoading = false;
        hasError = true;
      });
      debugPrint('Error loading clients: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error loading clients: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _filterClients(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        filteredClients = clients.where((item) {
          return item.values.any((value) =>
              value.toString().toLowerCase().contains(query.toLowerCase()));
        }).toList();
        _animationController.reset();
        _animationController.forward();
      });
    });
  }

  void _navigateToCreateClient() async {
    final dataService = widget.dataService;

    final newClient = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClientCreatePage(dataService: dataService),
      ),
    );

    if (!mounted || newClient == null) return;

    if (newClient['success'] == true) {
      // Reload the entire client list to get fresh data from server
      _loadClients();
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Client created successfully'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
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
            _buildTitleAndCreateButton(padding),
            _buildSearchField(padding),
            const SizedBox(height: 8),
            _buildClientList(padding, width),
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
                    context, MaterialPageRoute(builder: (_) => DashboardPage())),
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
                          Navigator.pushReplacementNamed(context, '/login');
                        },
                        child: const Text('Logout')),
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

  Widget _buildTitleAndCreateButton(double padding) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Client List',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF212121))), // Charcoal Gray
              Text('Total: ${clients.length} clients',
                  style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
            ],
          ),
          ElevatedButton(
            onPressed: _navigateToCreateClient,
            style: ElevatedButton.styleFrom(
              backgroundColor: Color(0xFFB2EBF2), // Pastel Teal
              foregroundColor: Color(0xFF212121), // Charcoal Gray text
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('+', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: Color(0xFF212121))),
                SizedBox(width: 4),
                Text('Create', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF212121))),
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
        onChanged: _filterClients,
        style: TextStyle(color: Color(0xFF212121)), // Charcoal Gray text
        decoration: InputDecoration(
          hintText: 'Search clients...',
          hintStyle: TextStyle(color: Color(0xFF757575)), // Medium Gray
          prefixIcon: Icon(Icons.search, color: Colors.blue[900]),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  Widget _buildClientList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadClients,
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
                          onPressed: _loadClients,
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
                    child: filteredClients.isEmpty
                        ? Center(child: Text('No clients found', style: TextStyle(color: Color(0xFF212121)))) // Charcoal Gray
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredClients.length,
                            itemBuilder: (context, index) {
                              var item = filteredClients[index];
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
                                      Text('Contact: ${item['contact']}',
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Mobile: ${item['mobile']}', 
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('City: ${item['city']}', 
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Country: ${item['country']}', 
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                    ],
                                  ),
                                  trailing: Icon(Icons.business, color: Colors.blue[900]),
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
