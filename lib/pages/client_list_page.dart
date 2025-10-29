import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';
import 'client_create_page.dart';
import 'dashboard_page.dart';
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
          'city': item['city']?.toString() ?? item['City']?.toString() ?? 'N/A',
          'country': item['country']?.toString() ?? item['Country']?.toString() ?? 'N/A',
          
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
            backgroundColor: AppColors.error,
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
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        return AppColors.success;
      case 'BLOCK':
        return AppColors.error;
      case 'INVALID':
        return AppColors.warning;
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
      backgroundColor: AppColors.background,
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
              const Text('Client List',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              Text('Total: ${clients.length} clients',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
          ElevatedButton(
            onPressed: _navigateToCreateClient,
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
                Text('+', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                SizedBox(width: 4),
                Text('Create', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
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
        style: const TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: 'Search clients...',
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

  Widget _buildClientList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadClients,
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
                          onPressed: _loadClients,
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
                    child: filteredClients.isEmpty
                        ? const Center(child: Text('No clients found', style: TextStyle(color: AppColors.textPrimary)))
                        : ListView.builder(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            itemCount: filteredClients.length,
                            itemBuilder: (context, index) {
                              var item = filteredClients[index];
                              return Card(
                                color: Colors.white,
                                elevation: 2,
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(color: AppColors.cardBorder.withOpacity(0.3)),
                                ),
                                child: ListTile(
                                  title: Text(item['client_name'] ?? 'N/A',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: AppColors.textPrimary)),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text('City: ${item['city']}', 
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                      const SizedBox(height: 2),
                                      Text('Country: ${item['country']}', 
                                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                    ],
                                  ),
                                  trailing: const Icon(Icons.business, color: AppColors.primary),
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
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (lastUpdated != null)
            Text(
              'Last updated: ${_dateFormat.format(lastUpdated!)}',
              style: TextStyle(fontSize: width * 0.025, color: AppColors.textSecondary),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.copyright_rounded, color: Colors.grey[600], size: 14),
              const SizedBox(width: 8),
              Text(
                'Powered by Fresa Technologies',
                style: TextStyle(fontSize: width * 0.025, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Updated Bottom Sheet with Fixed Client Name Header and Close Cross Symbol
  void _showClientDetailsBottomSheet(
      BuildContext context, Map<String, dynamic> client) {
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
                            'Client Details',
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
                        client['client_name'] ?? 'N/A',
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
                                      color: AppColors.background.withOpacity(0.3),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.cardBorder),
                                    ),
                                    child: Text(
                                      client['remarks'].toString(),
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 15),
                                ],
                              ),
                            
                            const SizedBox(height: 10),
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

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _infoRow(String label, dynamic value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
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
              (value == null || value.toString().trim().isEmpty || value.toString() == 'N/A')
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
