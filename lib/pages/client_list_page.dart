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
        return {
          // Basic Info (for list display) - FIXED FIELD MAPPING
          'client_name': item['Client_Name']?.toString() ?? item['Client']?.toString() ?? 'N/A',
          'mobile': item['Mobile']?.toString() ?? 'N/A',
          'email': item['Email']?.toString() ?? 'N/A',
          'city': item['city']?.toString() ?? item['City']?.toString() ?? 'N/A', // Check lowercase first
          'country': item['country']?.toString() ?? item['Country']?.toString() ?? 'N/A', // Check both cases
          
          // Complete Details (for popup)
          'record_status': item['Record_Status']?.toString() ?? 'ACTIVE',
          'door_no': item['Door_No']?.toString() ?? '',
          'building_name': item['Building_Name']?.toString() ?? '',
          'street': item['Street']?.toString() ?? '',
          'area': item['Area']?.toString() ?? '',
          'state': item['State']?.toString() ?? '',
          'zip_code': item['Zip_Code']?.toString() ?? '',
          'phone': item['Phone']?.toString() ?? '',
          'port': item['Port']?.toString() ?? '',
          'vat_no': item['VAT_No']?.toString() ?? '',
          'state_code': item['State_Code']?.toString() ?? '',
          'gstin_registered': item['GSTIN_Registered']?.toString() ?? '',
          'gstin': item['GSTIN']?.toString() ?? '',
          'rcm_applicable': item['RCM_Applicable']?.toString() ?? '',
          'remarks': item['Remarks']?.toString() ?? '',
          
          // Legacy fields for backward compatibility
          'refID': item['Ref_id']?.toString() ?? 'N/A',
          'contact': item['ContactName']?.toString() ?? item['Contact_Person']?.toString() ?? 'N/A',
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
          debugPrint('Client ${i + 1}: ${client['client_name']}, City: ${client['city']}, Country: ${client['country']}, Status: ${client['record_status']}');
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

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        return Colors.green;
      case 'BLOCK':
        return Colors.red;
      case 'INVALID':
        return Colors.orange;
      case 'PENDING':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }

  Widget _getStatusChip(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _getStatusColor(status).withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _getStatusColor(status)),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(
          color: _getStatusColor(status),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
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
                                  title: Text(item['client_name'] ?? 'N/A',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: Color(0xFF212121))), // Charcoal Gray
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text('City: ${item['city']}', 
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                      const SizedBox(height: 2),
                                      Text('Country: ${item['country']}', 
                                          style: TextStyle(fontSize: 12, color: Color(0xFF757575))), // Medium Gray
                                    ],
                                  ),
                                  trailing: Icon(Icons.business, color: Colors.blue[900]),
                                  onTap: () => _showClientDetailsBottomSheet(context, item),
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

  /// 🔹 Modern CRM-style Animated Bottom Sheet for Client Details
  void _showClientDetailsBottomSheet(
      BuildContext context, Map<String, dynamic> client) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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
              return SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.grey[400],
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    
                    // Client Name only (status chip removed)
                    Center(
                      child: Text(
                        client['client_name'] ?? 'N/A',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.blueAccent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    
                    // Address Section
                    _buildSectionHeader('Address Information'),
                    _infoRow('Door No', client['door_no']),
                    _infoRow('Building', client['building_name']),
                    _infoRow('Street', client['street']),
                    _infoRow('Area', client['area']),
                    _infoRow('City', client['city']),
                    _infoRow('State', client['state']),
                    _infoRow('Country', client['country']),
                    _infoRow('Zip Code', client['zip_code']),
                    
                    const SizedBox(height: 15),
                    
                    // Contact Section
                    _buildSectionHeader('Contact Information'),
                    _infoRow('Contact Name', client['contact']),
                    _infoRow('Phone', client['phone']),
                    _infoRow('Mobile', client['mobile']),
                    _infoRow('Email', client['email']),
                    
                    const SizedBox(height: 15),
                    
                    // Business Section
                    _buildSectionHeader('Business Information'),
                    _infoRow('Port', client['port']),
                    _infoRow('VAT No', client['vat_no']),
                    _infoRow('State Code', client['state_code']),
                    _infoRow('GSTIN Registered', client['gstin_registered'] == 'Y' ? 'Yes' : 'No'),
                    _infoRow('GSTIN', client['gstin']),
                    _infoRow('RCM Applicable', client['rcm_applicable'] == 'Y' ? 'Yes' : 'No'),
                    
                    const SizedBox(height: 15),
                    
                    // Remarks Section
                    if (client['remarks'] != null && client['remarks'].toString().isNotEmpty && client['remarks'] != 'N/A')
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSectionHeader('Remarks'),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: Text(
                              client['remarks'].toString(),
                              style: const TextStyle(
                                color: Color(0xFF424242),
                                fontSize: 14,
                              ),
                            ),
                          ),
                          const SizedBox(height: 15),
                        ],
                      ),
                    
                    const SizedBox(height: 10),
                    Center(
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                        label: const Text("Close"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Colors.blueAccent,
        ),
      ),
    );
  }

  Widget _infoRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              "$label:",
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Color(0xFF212121),
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              (value == null || value.toString().trim().isEmpty || value.toString() == 'N/A')
                  ? '-'
                  : value.toString(),
              style: const TextStyle(
                color: Color(0xFF424242),
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
