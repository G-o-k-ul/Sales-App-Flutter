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
          // ✅ UPDATED: Clean handling of null/empty values - show blank instead of N/A
          'client_name': item['Client_Name']?.toString() ?? item['Client']?.toString() ?? '',
          'mobile': item['Mobile']?.toString() ?? '',
          'email': item['Email']?.toString() ?? '',
          'city': item['city']?.toString() ?? item['City']?.toString() ?? '',
          'country': item['country']?.toString() ?? item['Country']?.toString() ?? '',
          
          // Complete Details (for popup)
          'record_status': item['Record_Status']?.toString() ?? 'PENDING',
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
          'refID': item['Ref_id']?.toString() ?? '',
          'contact': item['ContactName']?.toString() ?? item['Contact_Person']?.toString() ?? '',
        };
      }).toList();

      setState(() {
        clients = newClients;
        filteredClients = List.from(clients);
        isLoading = false;
        lastUpdated = DateTime.now();
        _animationController.forward();
      });

      debugPrint('=== CLIENT LIST DEBUG ===');
      debugPrint('Total clients loaded: ${clients.length}');
      if (clients.isNotEmpty) {
        debugPrint('Sample client data:');
        for (int i = 0; i < (clients.length > 3 ? 3 : clients.length); i++) {
          var client = clients[i];
          debugPrint('Client ${i + 1}: ${client['client_name']}, City: ${client['city']}, Country: ${client['country']}, Status: ${client['record_status']}');
        }
        
        // ✅ ADD: Status distribution count
        final statusCounts = <String, int>{};
        for (var client in clients) {
          final status = client['record_status']?.toString().toUpperCase() ?? 'UNKNOWN';
          statusCounts[status] = (statusCounts[status] ?? 0) + 1;
        }
        debugPrint('📊 STATUS DISTRIBUTION: $statusCounts');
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
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Error loading clients: $e',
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

  void _filterClients(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      setState(() {
        filteredClients = query.isEmpty
            ? List.from(clients)
            : clients.where((item) {
                final clientName = (item['client_name'] ?? '').toLowerCase();
                final city = (item['city'] ?? '').toLowerCase();
                final country = (item['country'] ?? '').toLowerCase();
                final mobile = (item['mobile'] ?? '').toLowerCase();
                final email = (item['email'] ?? '').toLowerCase();
                final contact = (item['contact'] ?? '').toLowerCase();
                
                final searchTerm = query.toLowerCase();
                
                return clientName.contains(searchTerm) ||
                    city.contains(searchTerm) ||
                    country.contains(searchTerm) ||
                    mobile.contains(searchTerm) ||
                    email.contains(searchTerm) ||
                    contact.contains(searchTerm);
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
      _loadClients();
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
              SizedBox(width: 10),
              Text('Client created successfully', style: TextStyle(fontSize: 13)),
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
              Row(
                children: [
                  Text('Total: ${clients.length} clients',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  if (filteredClients.length != clients.length) ...[
                    const Text(' • ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    Text(
                      'Filtered: ${filteredClients.length}',
                      style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w600)
                    ),
                  ],
                ],
              ),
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
          hintText: 'Search by Client Name / City / Country / Mobile / Email',
          hintStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: AppColors.primary),
          suffixIcon: searchController.text.isNotEmpty 
            ? IconButton(
                icon: const Icon(Icons.clear, color: AppColors.textSecondary),
                onPressed: () {
                  searchController.clear();
                  _filterClients('');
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

  Widget _buildClientList(double padding, double width) {
    return Expanded(
      child: RefreshIndicator(
        onRefresh: _loadClients,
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
                      'Loading clients...',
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
                          "Failed to load client data.",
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
                          onPressed: _loadClients,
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
                    child: filteredClients.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.business_outlined, size: 48, color: Colors.grey),
                                const SizedBox(height: 16),
                                Text(
                                  searchController.text.isNotEmpty 
                                    ? 'No clients found matching your search'
                                    : 'No clients found',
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
                                      _filterClients('');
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
                            itemCount: filteredClients.length,
                            itemBuilder: (context, index) {
                              final client = filteredClients[index];
                              return _buildClientCard(client, index);
                            },
                          ),
                  ),
      ),
    );
  }

  // ✅ UPDATED: List card now ALWAYS shows City and Country regardless of empty values
  Widget _buildClientCard(Map<String, dynamic> client, int index) {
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
          client['client_name']?.toString().isNotEmpty == true 
            ? client['client_name'] 
            : 'Unnamed Client',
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
            
            // ✅ UPDATED: ALWAYS show City (even if empty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'City: ${client['city']?.toString().trim().isNotEmpty == true ? client['city'] : ''}',
                style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            
            // ✅ UPDATED: ALWAYS show Country (even if empty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Country: ${client['country']?.toString().trim().isNotEmpty == true ? client['country'] : ''}',
                style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            
            // Mobile with icon - only show if value exists
            if (client['mobile']?.toString().trim().isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.phone, size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      client['mobile'],
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            // Email with icon - only show if value exists
            if (client['email']?.toString().trim().isNotEmpty == true)
              Row(
                children: [
                  const Icon(Icons.email, size: 12, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      client['email'],
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
          ],
        ),
        // Card tap opens details
        onTap: () => _showClientDetailsBottomSheet(context, client),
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
                'Last updated: ${_dateFormat.format(lastUpdated!)}',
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

  // ✅ UPDATED: Details page with reduced gaps and compact layout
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
                              'Client Details',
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
                    
                    // ✅ UPDATED: Content with reduced gaps and compact spacing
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
                                child: Text(
                                  client['client_name']?.toString().isNotEmpty == true 
                                    ? client['client_name'] 
                                    : 'Unnamed Client',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 20, // Reduced from 22
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              
                              const SizedBox(height: 16), // Reduced from 24
                              
                              // All details in key-value format with reduced gaps
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Basic Information
                                  _buildKeyValueRow('Client Name', client['client_name']),
                                  _buildKeyValueRow('Contact Person', client['contact']),
                                  
                                  // Compact separator
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                    child: Divider(color: AppColors.cardBorder),
                                  ),
                                  
                                  // Address Information  
                                  _buildKeyValueRow('Door No', client['door_no']),
                                  _buildKeyValueRow('Building', client['building_name']),
                                  _buildKeyValueRow('Street', client['street']),
                                  _buildKeyValueRow('Area', client['area']),
                                  _buildKeyValueRow('City', client['city']),
                                  _buildKeyValueRow('State', client['state']),
                                  _buildKeyValueRow('Country', client['country']),
                                  _buildKeyValueRow('Zip Code', client['zip_code']),
                                  
                                  // Compact separator
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                    child: Divider(color: AppColors.cardBorder),
                                  ),
                                  
                                  // Contact Information
                                  _buildKeyValueRow('Phone', client['phone']),
                                  _buildKeyValueRow('Mobile', client['mobile']),
                                  _buildKeyValueRow('Email', client['email']),
                                  
                                  // Compact separator
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                    child: Divider(color: AppColors.cardBorder),
                                  ),
                                  
                                  // Business Information
                                  _buildKeyValueRow('Port', client['port']),
                                  _buildKeyValueRow('VAT No', client['vat_no']),
                                  _buildKeyValueRow('State Code', client['state_code']),
                                  _buildKeyValueRow('GSTIN Registered', 
                                    client['gstin_registered'] == 'Y' ? 'Yes' : 
                                    client['gstin_registered'] == 'N' ? 'No' : 
                                    client['gstin_registered']),
                                  _buildKeyValueRow('GSTIN', client['gstin']),
                                  _buildKeyValueRow('RCM Applicable', 
                                    client['rcm_applicable'] == 'Y' ? 'Yes' : 
                                    client['rcm_applicable'] == 'N' ? 'No' : 
                                    client['rcm_applicable']),
                                  
                                  // Remarks (if exists)
                                  if (_hasValue(client['remarks'])) ...[
                                    const Padding(
                                      padding: EdgeInsets.symmetric(vertical: 8), // Reduced from 16
                                      child: Divider(color: AppColors.cardBorder),
                                    ),
                                    _buildKeyValueRow('Remarks', client['remarks'], multiline: true),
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

  // ✅ UPDATED: Key-Value row with reduced bottom padding
  Widget _buildKeyValueRow(
    String key, 
    dynamic value, {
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
          
          // Value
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
        ],
      ),
    );
  }

  // Helper method to check if value exists and is not empty
  bool _hasValue(dynamic value) {
    return value != null && 
           value.toString().trim().isNotEmpty;
  }

  // Helper method to check if remarks exist (kept for backward compatibility)
  bool _hasRemarks(Map<String, dynamic> client) {
    return _hasValue(client['remarks']);
  }
}
