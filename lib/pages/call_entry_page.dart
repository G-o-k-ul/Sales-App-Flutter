// File: lib/pages/call_entry_page.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';

class CallEntryPage extends StatefulWidget {
  final DataService dataService;

  const CallEntryPage({super.key, required this.dataService});

  @override
  State<CallEntryPage> createState() => _CallEntryPageState();
}

class _CallEntryPageState extends State<CallEntryPage> {
  // Call Activity LOV - hardcoded list with exact case preservation
  static const List<String> callActivityOptions = [
    'POSITIVE',
    'TELECALL NEW CUSTOMER SUBSEQUENT FOLLOWUP',
    'Telecall - Existing customer',
    'Telecall - Prospective customer',
    'Telecall - Prospective customer subsequent followup',
    'Telecall - Lost customer',
    'Telecall - Lost customer subsequent followup',
    'Visit - New customer first visit',
    'Visit - New customer subsequent followup',
    'Visit - Existing customer',
    'joint visit',
    'Visit - Prospective customer',
    'Visit - Prospective customer subsequent followup',
    'Visit - Lost customer',
    'Visit - Lost customer subsequent followup',
    'Cold Call',
    'Cold Call Follwup',
    'Prospect',
    'Hot Prospect',
    'Pre-plan Sales Call',
    'Combined call',
    'new customer',
    'Actual',
    'planed',
    'Email markering',
    'joint call',
    'jiwoo',
    'New call',
  ];

  final Map<String, TextEditingController> controllers = {};
  final TextEditingController phoneController = TextEditingController();
  final Set<String> errorFields = {};
  final Map<String, String> fieldErrors = {}; // For specific field errors
  bool isLoading = true;
  String fullPhoneNumber = "";
  
  // Client LOV related variables
  List<Map<String, dynamic>> clientList = [];
  Map<String, dynamic>? selectedClient;
  bool isLoadingClients = false;

  final Map<String, dynamic> callBodyTemplate = {
    "client_name": "",
    "client_contact_name": "",
    "client_contact_no": "",
    "client_address": "",
    "call_date": "",
    "call_activity": "",
    "sales_person_remarks": "",
    "latitude": "",
    "longitude": ""
  };

  // Map for field labels with proper text formatting
  final Map<String, String> fieldLabels = {
    'client_name': 'Client Name',
    'client_contact_name': 'Client Contact Name',
    'client_contact_no': 'Client Contact Number',
    'client_address': 'Client Address',
    'call_date': 'Call Date',
    'call_activity': 'Call Activity',
    'sales_person_remarks': 'Sales Person Remarks',
    'latitude': 'Latitude',
    'longitude': 'Longitude',
  };

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _initLocation();
    _loadClients();
    controllers['call_date']?.text =
        DateFormat('dd-MMM-yy').format(DateTime.now()).toUpperCase();
  }

  void _initializeControllers() {
    for (var key in callBodyTemplate.keys) {
      controllers[key] = TextEditingController();
    }
    setState(() => isLoading = false);
  }

  // Load clients from API
  Future<void> _loadClients() async {
    setState(() => isLoadingClients = true);
    
    try {
      final dataService = widget.dataService;
      await dataService.loadSession();
      
      final apiData = await dataService.getClients();
      
      // Debug first client to see available fields
      if (apiData.isNotEmpty) {
        debugPrint('=== API CLIENT FIELDS ===');
        debugPrint('First client keys: ${apiData.first.keys.toList()}');
        debugPrint('Sample mobile field: ${apiData.first['Mobile']} or ${apiData.first['mobile']}');
        debugPrint('========================');
      }
      
      final clients = apiData.map((item) {
        // Clean mobile number before storing - prioritize Mobile field
        String rawMobile = item['Mobile']?.toString() ?? 
                          item['mobile']?.toString() ?? 
                          item['MOBILE']?.toString() ?? '';
        
        // Also clean phone as backup
        String rawPhone = item['Phone']?.toString() ?? 
                         item['phone']?.toString() ?? 
                         item['PHONE']?.toString() ?? '';
        
        return {
          // Using the same field mapping as client_list_page.dart
          'client_name': item['Client_Name']?.toString() ?? item['Client']?.toString() ?? 'N/A',
          'mobile': _removeCountryCode(rawMobile),  // Clean mobile number - THIS IS THE KEY FIELD
          'phone': _removeCountryCode(rawPhone),   // Clean phone number as backup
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

      // Filter only active clients
      setState(() {
        clientList = clients.where((client) => 
          client['record_status'].toString().toUpperCase() == 'ACTIVE'
        ).toList();
        isLoadingClients = false;
      });

      debugPrint('Loaded ${clientList.length} active clients');
      
    } catch (e) {
      setState(() => isLoadingClients = false);
      debugPrint('Error loading clients: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading clients: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Build client address from components
  String _buildClientAddress(Map<String, dynamic> client) {
    List<String> addressParts = [];
    
    if (client['door_no']?.isNotEmpty == true) {
      addressParts.add(client['door_no']);
    }
    if (client['building_name']?.isNotEmpty == true) {
      addressParts.add(client['building_name']);
    }
    if (client['street']?.isNotEmpty == true) {
      addressParts.add(client['street']);
    }
    if (client['area']?.isNotEmpty == true) {
      addressParts.add(client['area']);
    }
    if (client['city']?.isNotEmpty == true) {
      addressParts.add(client['city']);
    }
    if (client['state']?.isNotEmpty == true) {
      addressParts.add(client['state']);
    }
    if (client['country']?.isNotEmpty == true) {
      addressParts.add(client['country']);
    }
    if (client['zip_code']?.isNotEmpty == true) {
      addressParts.add(client['zip_code']);
    }
    
    return addressParts.join(', ').toUpperCase();
  }

  // Function to remove country code from phone number
  String _removeCountryCode(String phoneNumber) {
    if (phoneNumber.isEmpty || phoneNumber == 'N/A') return phoneNumber;
    
    // Remove common country code patterns
    String cleanNumber = phoneNumber.replaceAll(RegExp(r'[\s\-\(\)]'), ''); // Remove spaces, dashes, parentheses
    
    // Common country code patterns to remove
    List<String> countryCodes = ['+91', '+1', '+44', '+61', '+33', '+49', '+86', '+81', '+971', '+966', '+65'];
    
    for (String code in countryCodes) {
      if (cleanNumber.startsWith(code)) {
        cleanNumber = cleanNumber.substring(code.length);
        break;
      }
    }
    
    // Also handle cases where + is not present but number starts with country code
    if (cleanNumber.startsWith('91') && cleanNumber.length > 10) {
      // For India, if number is longer than 10 digits and starts with 91
      cleanNumber = cleanNumber.substring(2);
    } else if (cleanNumber.startsWith('1') && cleanNumber.length == 11) {
      // For US/Canada, if number is 11 digits and starts with 1
      cleanNumber = cleanNumber.substring(1);
    } else if (cleanNumber.startsWith('44') && cleanNumber.length > 10) {
      // For UK, if number is longer than 10 digits and starts with 44
      cleanNumber = cleanNumber.substring(2);
    }
    
    // If still empty or too short, return original
    if (cleanNumber.isEmpty || cleanNumber.length < 7) {
      return phoneNumber;
    }
    
    return cleanNumber;
  }

  // Add this method to debug mobile number specifically
  void _debugMobileData(Map<String, dynamic> client) {
    debugPrint('=== MOBILE NUMBER DEBUG ===');
    debugPrint('Client Name: ${client['client_name']}');
    debugPrint('Mobile field: "${client['mobile']}" (type: ${client['mobile']?.runtimeType})');
    debugPrint('Mobile isEmpty: ${client['mobile']?.toString().isEmpty}');
    debugPrint('Mobile != N/A: ${client['mobile']?.toString() != 'N/A'}');
    debugPrint('Phone field (backup): "${client['phone']}" (type: ${client['phone']?.runtimeType})');
    debugPrint('==========================');
  }

  // Handle client selection and auto-fill fields - UPDATED TO USE MOBILE ONLY
  void _onClientSelected(Map<String, dynamic> client) {
    _debugMobileData(client); // Debug mobile number data
    
    // Get values first using the correct field names
    String contactName = client['contact']?.toString() ?? '';
    
    // Prioritize mobile number for contact number - MOBILE ONLY
    String contactNumber = '';
    if (client['mobile']?.toString().isNotEmpty == true && 
        client['mobile'].toString() != 'N/A' && 
        client['mobile'].toString().trim().isNotEmpty) {
      contactNumber = client['mobile'].toString();
      debugPrint('✅ Using mobile number: $contactNumber');
    } else {
      debugPrint('⚠️ No mobile number found for client: ${client['client_name']}');
    }
    
    String clientAddress = _buildClientAddress(client);
    
    setState(() {
      selectedClient = client;
      
      // Auto-fill client name
      controllers['client_name']?.text = client['client_name'].toString().toUpperCase();
      
      // Auto-fill client contact name
      controllers['client_contact_name']?.text = contactName.toUpperCase();
      
      // Auto-fill client contact number from mobile field only
      if (contactNumber.isNotEmpty) {
        phoneController.text = contactNumber;
        fullPhoneNumber = '+91$contactNumber'; // Default to India country code
        debugPrint('📱 Mobile number set: $contactNumber -> $fullPhoneNumber');
      } else {
        phoneController.clear();
        fullPhoneNumber = '';
        debugPrint('❌ Mobile field is empty for client: ${client['client_name']}');
      }
      
      // Auto-fill client address
      controllers['client_address']?.text = clientAddress;
      
      // Clear any validation errors for auto-filled fields
      errorFields.removeAll(['client_name', 'client_contact_name', 'client_contact_no', 'client_address']);
      fieldErrors.removeWhere((key, value) => ['client_name', 'client_contact_name', 'client_contact_no', 'client_address'].contains(key));
    });
    
    // Debug print statements
    debugPrint('Selected client: ${client['client_name']}');
    debugPrint('Auto-filled contact: $contactName');
    debugPrint('Mobile from client list: ${client['mobile']}');
    debugPrint('Final phone number: $fullPhoneNumber');
    debugPrint('Auto-filled address: $clientAddress');
  }

  // Show client selection dialog
  void _showClientSelectionDialog() {
    if (clientList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No clients available. Please check your internet connection.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return ClientSelectionDialog(
          clients: clientList,
          onClientSelected: _onClientSelected,
        );
      },
    );
  }

  void _clearErrors() {
    setState(() {
      errorFields.clear();
      fieldErrors.clear();
    });
  }

  void _setFieldError(String field, String error) {
    setState(() {
      errorFields.add(field);
      fieldErrors[field] = error;
    });
  }

  Future<void> _initLocation() async {
    PermissionStatus status = await Permission.location.status;
    if (!status.isGranted) status = await Permission.location.request();
    if (!status.isGranted) return;

    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return;
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      controllers["latitude"]?.text = position.latitude.toString();
      controllers["longitude"]?.text = position.longitude.toString();
    } catch (e) {
      debugPrint("Location Error: $e");
    }
  }

  Future<void> _pickDate(String key) async {
    DateTime initialDate = DateTime.now();
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Colors.blue[900]!,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: const Color(0xFF212121), // Charcoal Gray
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      controllers[key]?.text =
          DateFormat('dd-MMM-yy').format(pickedDate).toUpperCase();
      // Clear error when date is selected
      if (errorFields.contains(key)) {
        setState(() {
          errorFields.remove(key);
          fieldErrors.remove(key);
        });
      }
    }
  }

  bool isError(String key) => errorFields.contains(key);

  Future<void> _addCall() async {
    _clearErrors();
    final dataService = widget.dataService;

    Map<String, String> mandatoryFields = {
      'Client Name': 'client_name',
      'Client Contact Name': 'client_contact_name',
      'Client Contact Number': 'client_contact_no',
      'Call Date': 'call_date',
      'Call Activity': 'call_activity',
      'Sales Person Remarks': 'sales_person_remarks',
    };

    // Validate mandatory fields
    bool hasValidationErrors = false;
    for (var entry in mandatoryFields.entries) {
      if (entry.value == 'client_contact_no') {
        if (phoneController.text.trim().isEmpty) {
          _setFieldError(entry.value, "${entry.key} is required");
          hasValidationErrors = true;
        }
      } else if (controllers[entry.value]?.text.trim().isEmpty ?? true) {
        _setFieldError(entry.value, "${entry.key} is required");
        hasValidationErrors = true;
      }
    }

    if (hasValidationErrors) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill the mandatory fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final payload = {
      'call_date': controllers['call_date']!.text,
      'call_activity': controllers['call_activity']!.text,
      'client_name': controllers['client_name']!.text,
      'client_address': controllers['client_address']!.text,
      'client_contact_name': controllers['client_contact_name']!.text,
      'client_contact_no': fullPhoneNumber,
      'sales_person_remarks': controllers['sales_person_remarks']!.text,
      'latitude': controllers['latitude']!.text,
      'longitude': controllers['longitude']!.text,
      'emp_salesperson_id': dataService.empSalespersonId ?? '',
    };

    debugPrint('=== CALL PAYLOAD ===');
    debugPrint('client_contact_no: "${payload['client_contact_no']}"');
    debugPrint('phoneController.text: "${phoneController.text}"');
    debugPrint('call_activity: "${payload['call_activity']}"');
    debugPrint('sales_person_remarks: "${payload['sales_person_remarks']}"');
    debugPrint('Full payload: $payload');
    debugPrint('===================');

    setState(() => isLoading = true);
    
    try {
      bool success = await dataService.addCall(payload);

      setState(() => isLoading = false);

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Expanded(child: Text('Call created successfully')),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pop(context, {'success': true, ...payload});
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.error, color: Colors.white),
                SizedBox(width: 8),
                Expanded(child: Text('Failed to save call')),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _addCall,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      
      debugPrint('Add Call Error: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.wifi_off, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Network error: Please check your connection')),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Retry',
            textColor: Colors.white,
            onPressed: _addCall,
          ),
        ),
      );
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
    for (var c in controllers.values) c.dispose();
    phoneController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required bool isError,
    String? label,
    String? errorText,
    Widget? suffixIcon,
    bool isDropdown = false,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        color: isError ? Colors.red : const Color(0xFF757575), // Medium Gray
        fontSize: 12
      ),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF757575)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? Colors.red : const Color(0xFF757575), // Medium Gray
          width: isError ? 1.5 : 1
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? Colors.red : Colors.blue[900]!, // Deep Royal Blue
          width: 1.5
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: 12, 
        vertical: isDropdown ? 8 : 10
      ),
      errorText: errorText,
      errorStyle: const TextStyle(color: Colors.red, fontSize: 11),
      suffixIcon: suffixIcon,
      isDense: true,
    );
  }

  Widget buildField(String key) {
    bool readOnlyField = key == "latitude" || key == "longitude";
    bool isDateField = key == "call_date";
    bool isClientNameField = key == "client_name";
    bool isCallActivityField = key == "call_activity"; // Added this line

    final Set<String> mandatoryFields = {
      'client_name',
      'client_contact_name',
      'client_contact_no',
      'call_date',
      'call_activity',
      'sales_person_remarks',
    };

    Widget buildLabel(String label, bool isMandatory) {
      return RichText(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: errorFields.contains(key) ? Colors.red : const Color(0xFF212121), // Charcoal Gray
            fontSize: 12,
          ),
          children: isMandatory
              ? const [TextSpan(text: ' *', style: TextStyle(color: Colors.red))]
              : [],
        ),
      );
    }

    bool hasError = errorFields.contains(key);
    String? errorText = fieldErrors[key];

    if (key == "client_contact_no") {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 6),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              onChanged: (value) {
                // Update the full phone number for submission
                // We assume a default country code, e.g., +91 for India
                setState(() {
                  String trimmedValue = value.trim();
                  if (trimmedValue.isNotEmpty) {
                    fullPhoneNumber = "+91$trimmedValue"; 
                  } else {
                    fullPhoneNumber = "";
                  }

                  // Clear error when user starts typing
                  if (hasError) {
                    errorFields.remove(key);
                    fieldErrors.remove(key);
                  }
                });
              },
              style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
              decoration: _inputDecoration(
                isError: hasError,
                errorText: errorText,
              ),
            ),
          ],
        ),
      );
    }

    // Call Activity Dropdown Field
    if (isCallActivityField) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: controllers[key]?.text.isEmpty == true ? null : controllers[key]?.text,
              decoration: _inputDecoration(
                isError: hasError,
                errorText: errorText,
                isDropdown: true,
              ),
              style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
              dropdownColor: Colors.white,
              items: callActivityOptions.map((String activity) {
                return DropdownMenuItem<String>(
                  value: activity,
                  child: Text(
                    activity,
                    style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (String? newValue) {
                setState(() {
                  controllers[key]?.text = newValue ?? '';
                  // Clear error when user selects an option
                  if (hasError) {
                    errorFields.remove(key);
                    fieldErrors.remove(key);
                  }
                });
              },
              hint: const Text(
                'Select Call Activity',
                style: TextStyle(color: Color(0xFF757575), fontSize: 14),
              ),
              isExpanded: true,
              icon: Icon(
                Icons.arrow_drop_down,
                color: hasError ? Colors.red : const Color(0xFF757575),
              ),
              menuMaxHeight: 300, // Limit dropdown height for better UX
            ),
          ],
        ),
      );
    }

    if (isClientNameField) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: isLoadingClients ? null : _showClientSelectionDialog,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(
                    color: hasError ? Colors.red : const Color(0xFF757575),
                    width: hasError ? 1.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        controllers[key]?.text.isEmpty == true 
                            ? 'Select Client' 
                            : controllers[key]!.text,
                        style: TextStyle(
                          fontSize: 14,
                          color: controllers[key]?.text.isEmpty == true 
                              ? const Color(0xFF757575) 
                              : const Color(0xFF212121),
                        ),
                      ),
                    ),
                    if (isLoadingClients)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        Icons.arrow_drop_down,
                        color: hasError ? Colors.red : const Color(0xFF757575),
                      ),
                  ],
                ),
              ),
            ),
            if (hasError && errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 12),
                child: Text(
                  errorText,
                  style: const TextStyle(color: Colors.red, fontSize: 11),
                ),
              ),
          ],
        ),
      );
    }

    bool shouldUppercase = !(isDateField || readOnlyField);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
          const SizedBox(height: 6),
          TextField(
            controller: controllers[key],
            readOnly: readOnlyField || isDateField,
            maxLines: key == "sales_person_remarks" ? 3 : 1,
            textCapitalization: shouldUppercase
                ? TextCapitalization.characters
                : TextCapitalization.none,
            onChanged: shouldUppercase
                ? (val) {
                    controllers[key]!.value = controllers[key]!.value.copyWith(
                      text: val.toUpperCase(),
                      selection:
                          TextSelection.collapsed(offset: val.toUpperCase().length),
                    );
                    // Clear error when user starts typing
                    if (hasError) {
                      setState(() {
                        errorFields.remove(key);
                        fieldErrors.remove(key);
                      });
                    }
                  }
                : (val) {
                    // Clear error when user starts typing (for non-uppercase fields)
                    if (hasError) {
                      setState(() {
                        errorFields.remove(key);
                        fieldErrors.remove(key);
                      });
                    }
                  },
            style: const TextStyle(fontSize: 14, color: Color(0xFF212121)), // Charcoal Gray text
            decoration: _inputDecoration(
              isError: hasError,
              errorText: errorText,
              suffixIcon: isDateField
                  ? IconButton(
                      icon: Icon(
                        Icons.calendar_today, 
                        size: 18,
                        color: hasError ? Colors.red : const Color(0xFF757575), // Medium Gray
                      ),
                      onPressed: () => _pickDate(key),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    double padding = width * 0.04;

    return Scaffold(
      backgroundColor: const Color(0xFFE3F2FD), // Pastel Sky Blue background
      body: Stack(
        children: [
          isLoading
              ? Center(child: CircularProgressIndicator(color: Colors.blue[900]))
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 50),
                    child: Column(
                      children: [
                        // Header with Logout
                        Container(
                          color: Colors.blue[900], // Deep Royal Blue
                          padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                  Image.asset(
                                    'assets/logo.png',
                                    width: width * 0.08,
                                    height: width * 0.08,
                                    errorBuilder: (context, error, stackTrace) =>
                                        const Icon(Icons.image_not_supported,
                                            color: Colors.white, size: 26),
                                  ),
                                  SizedBox(width: width * 0.02),
                                  const Text(
                                    'FRESA SALES',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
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
                        ),
                        // Title
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: padding, vertical: 8),
                          child: const Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Call Entry',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF212121)), // Charcoal Gray
                            ),
                          ),
                        ),
                        // Form Content
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.symmetric(horizontal: padding),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ...callBodyTemplate.keys
                                    .map((key) => buildField(key))
                                    .toList(),
                                const SizedBox(height: 20),
                                Center(
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFB2EBF2), // Pastel Teal
                                      foregroundColor: const Color(0xFF212121), // Charcoal Gray text
                                      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                      elevation: 3,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: isLoading ? null : _addCall,
                                    child: isLoading
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2, color: Color(0xFF212121)), // Charcoal Gray
                                          )
                                        : const Text('Add Call'),
                                  ),
                                ),
                                const SizedBox(height: 20),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              color: Colors.white,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: const Text(
                '© Powered by Fresa Technologies',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF424242)), // Medium Gray
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Client Selection Dialog Widget - UPDATED TO SHOW MOBILE NUMBERS
class ClientSelectionDialog extends StatefulWidget {
  final List<Map<String, dynamic>> clients;
  final Function(Map<String, dynamic>) onClientSelected;

  const ClientSelectionDialog({
    super.key,
    required this.clients,
    required this.onClientSelected,
  });

  @override
  State<ClientSelectionDialog> createState() => _ClientSelectionDialogState();
}
class _ClientSelectionDialogState extends State<ClientSelectionDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> filteredClients = [];

  @override
  void initState() {
    super.initState();
    filteredClients = List.from(widget.clients);
  }

  // Updated search to include mobile numbers
  void _filterClients(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredClients = List.from(widget.clients);
      } else {
        filteredClients = widget.clients.where((client) {
          String clientName = client['client_name'].toString().toLowerCase();
          String mobile = client['mobile']?.toString().toLowerCase() ?? '';
          
          return clientName.contains(query.toLowerCase()) ||
                 mobile.contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Select Client',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 500,
        child: Column(
          children: [
            // Search field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search clients or mobile numbers...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onChanged: _filterClients,
            ),
            const SizedBox(height: 16),
            // Client list - showing client names and mobile numbers
            Expanded(
              child: filteredClients.isEmpty
                  ? const Center(
                      child: Text(
                        'No clients found',
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filteredClients.length,
                      itemBuilder: (context, index) {
                        final client = filteredClients[index];
                        String mobileNumber = client['mobile']?.toString() ?? '';
                        
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, 
                              vertical: 8
                            ),
                            title: Text(
                              client['client_name'].toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 15,
                              ),
                            ),
                            subtitle: mobileNumber.isNotEmpty && mobileNumber != 'N/A'
                              ? Text(
                                  'Mobile: $mobileNumber',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey,
                                  ),
                                )
                              : const Text(
                                  'No mobile number',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.orange,
                                  ),
                                ),
                            onTap: () {
                              widget.onClientSelected(client);
                              Navigator.of(context).pop();
                            },
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (mobileNumber.isNotEmpty && mobileNumber != 'N/A')
                                  const Icon(
                                    Icons.phone_android,
                                    size: 16,
                                    color: Colors.green,
                                  )
                                else
                                  const Icon(
                                    Icons.phone_disabled,
                                    size: 16,
                                    color: Colors.orange,
                                  ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_ios, 
                                  size: 16,
                                  color: Colors.grey,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
