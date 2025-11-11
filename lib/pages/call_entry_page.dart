import 'dart:async';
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
  List<Map<String, String>> callActivityOptions = [];

  final Map<String, TextEditingController> controllers = {};
  final TextEditingController phoneController = TextEditingController();
  final Set<String> errorFields = {};
  final Map<String, String> fieldErrors = {};
  bool isLoading = true;
  bool isLoadingCallActivities = true;
  String fullPhoneNumber = "";
  
  // *** Client List Integration ***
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

  final Set<String> mandatoryFields = {
    'client_name',
    'client_contact_name',
    'client_contact_no',
    'call_date',
    'call_activity',
    'sales_person_remarks',
  };

  @override
  void initState() {
    super.initState();
    _initializeControllers();
    _checkSessionAndInitialize();
    controllers['call_date']?.text =
        DateFormat('dd-MMM-yy').format(DateTime.now()).toUpperCase();
  }

  // *** ENHANCED: Session validation on page load ***
  Future<void> _checkSessionAndInitialize() async {
    final dataService = widget.dataService;
    await dataService.loadSession();
    
    debugPrint('=== CALL ENTRY PAGE SESSION CHECK ===');
    debugPrint('Session valid: ${dataService.hasValidSession}');
    debugPrint('Employee ID: ${dataService.empSalespersonId}');
    
    if (!dataService.hasValidSession) {
      debugPrint('❌ No valid session found - redirecting to login');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please login to continue'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.pushReplacementNamed(context, '/login');
      }
      return;
    }
    
    // Initialize data only if session is valid
    _initLocation();
    _loadClients();
    _loadCallActivities();
  }

  void _initializeControllers() {
    for (var c in controllers.values) {
      c.dispose();
    }
    controllers.clear();

    for (var key in callBodyTemplate.keys) {
      controllers[key] = TextEditingController();
    }

    setState(() => isLoading = false);
  }
  
  String? _validateField(String fieldKey, String value) {
    if (mandatoryFields.contains(fieldKey)) {
      if (fieldKey == 'client_contact_no') {
        String cleanPhone = phoneController.text.trim().replaceAll(RegExp(r'[^\d]'), '');
        if (cleanPhone.isEmpty) {
          return 'Client Contact Number is required';
        }
        if (cleanPhone.length != 10) {
          return 'Please enter a valid 10-digit phone number';
        }
      } else if (value.trim().isEmpty) {
        return '${fieldLabels[fieldKey]} is required';
      }
    }
    
    switch (fieldKey) {
      case 'sales_person_remarks':
        if (value.trim().isEmpty) {
          return 'Sales Person Remarks is required';
        }
        if (value.trim().length < 5) {
          return 'Please provide more detailed remarks (minimum 5 characters)';
        }
        break;
      case 'client_contact_name':
        if (value.trim().isEmpty) {
          return 'Client Contact Name is required';
        }
        if (value.trim().length < 2) {
          return 'Please enter a valid contact name';
        }
        break;
      case 'client_name':
        if (value.trim().isEmpty) {
          return 'Please select a client';
        } 
        break;
        
      case 'call_activity':
        if (value.trim().isEmpty) {
          return 'Please select a call activity';
        }
        break;
    }

    return null;
  }

  void _validateFieldRealTime(String fieldKey, String value) {
    String? error = _validateField(fieldKey, value);
    
    setState(() {
      if (error != null) {
        errorFields.add(fieldKey);
        fieldErrors[fieldKey] = error;
      } else {
        errorFields.remove(fieldKey);
        fieldErrors.remove(fieldKey);
      }
    });
  }

  bool _isFormValid() {
    bool isValid = true;
    for (String field in mandatoryFields) {
      String value = '';
      if (field == 'client_contact_no') {
        value = phoneController.text;
      } else {
        value = controllers[field]?.text ?? '';
      }
      
      if (_validateField(field, value) != null) {
        isValid = false;
        break;
      }
    }
    
    return isValid && errorFields.isEmpty;
  }
  
  Future<void> _loadCallActivities() async {
    setState(() => isLoadingCallActivities = true);
    
    try {
      final dataService = widget.dataService;
      await dataService.loadSession();
      
      debugPrint('=== STARTING CALL ACTIVITIES LOAD ===');
      debugPrint('Session valid: ${dataService.hasValidSession}');
      
      final apiData = await dataService.getCallActivities();
      
      debugPrint('=== CALL ACTIVITIES API RESPONSE ===');
      debugPrint('Total activities received: ${apiData.length}');
      
      if (apiData.isNotEmpty) {
        debugPrint('First activity structure: ${apiData.first}');
        
        setState(() {
          callActivityOptions = apiData.map<Map<String, String>>((item) {
            final displayName = item['sca_display_name']?.toString() ?? 'N/A';
            final returnValue = item['sca_return_value']?.toString() ?? 'N/A';
            
            return {
              'display': displayName,
              'value': returnValue,
            };
          }).toList();
          isLoadingCallActivities = false;
        });
        
        debugPrint('✅ Successfully loaded ${callActivityOptions.length} call activities');
        
      } else {
        debugPrint('⚠️ No call activities found in API response');
        setState(() {
          callActivityOptions = [];
          isLoadingCallActivities = false;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No call activities available. Please contact support.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
      
    } catch (e, stackTrace) {
      debugPrint('❌ Error loading call activities: $e');
      debugPrint('Stack trace: $stackTrace');
      
      setState(() {
        callActivityOptions = [];
        isLoadingCallActivities = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading call activities: ${e.toString().length > 100 ? e.toString().substring(0, 100) + '...' : e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _loadCallActivities,
            ),
          ),
        );
      }
    }
  }

  // *** CORRECTED: Client loading with proper Ref_id handling ***
  Future<void> _loadClients() async {
    setState(() => isLoadingClients = true);
    
    try {
      final dataService = widget.dataService;
      await dataService.loadSession();
      
      debugPrint('=== STARTING CLIENT LIST LOAD ===');
      debugPrint('Session valid: ${dataService.hasValidSession}');
      
      if (!dataService.hasValidSession) {
        debugPrint('❌ Invalid session - cannot load clients');
        setState(() => isLoadingClients = false);
        return;
      }
      
      final clientData = await dataService.getClients();
      
      debugPrint('=== CLIENT LIST API RESPONSE ===');
      debugPrint('Total clients received: ${clientData.length}');
      
      if (clientData.isNotEmpty) {
        debugPrint('First client structure: ${clientData.first}');
        debugPrint('Sample client name: ${clientData.first['Client']}');
        debugPrint('Sample Ref_id from API: ${clientData.first['Ref_id']}');
        debugPrint('Sample mobile: ${clientData.first['mobile']}');
        debugPrint('Sample phone: ${clientData.first['phone']}');
        
        setState(() {
          clientList = clientData.map<Map<String, dynamic>>((item) {
            // *** CORRECTED: Map client data properly ***
            String clientName = item['Client']?.toString() ?? 'N/A';
            String refId = item['Ref_id']?.toString() ?? '';
            
            // Handle phone numbers (remove country codes and clean)
            String mobile = _cleanPhoneFromAPI(item['mobile']?.toString() ?? '');
            String phone = _cleanPhoneFromAPI(item['phone']?.toString() ?? '');
            
            // Build address from available fields (handling nulls properly)
            List<String> addressParts = [];
            
            // Add non-null address components
            if (item['door_no'] != null && item['door_no'].toString().trim().isNotEmpty) {
              addressParts.add(item['door_no'].toString().trim());
            }
            if (item['building'] != null && item['building'].toString().trim().isNotEmpty) {
              addressParts.add(item['building'].toString().trim());
            }
            if (item['street'] != null && item['street'].toString().trim().isNotEmpty) {
              addressParts.add(item['street'].toString().trim());
            }
            if (item['area'] != null && item['area'].toString().trim().isNotEmpty) {
              addressParts.add(item['area'].toString().trim());
            }
            if (item['city'] != null && item['city'].toString().trim().isNotEmpty) {
              addressParts.add(item['city'].toString().trim());
            }
            if (item['state'] != null && item['state'].toString().trim().isNotEmpty) {
              addressParts.add(item['state'].toString().trim());
            }
            if (item['zip_code'] != null && item['zip_code'].toString().trim().isNotEmpty) {
              addressParts.add(item['zip_code'].toString().trim());
            }
            if (item['Country'] != null && item['Country'].toString().trim().isNotEmpty) {
              addressParts.add(item['Country'].toString().trim());
            }
            
            return <String, dynamic>{
              'client_name': clientName,
              'Ref_id': refId, // ✅ Keep original field name for mapping to client_id
              'mobile': mobile,
              'phone': phone,
              'email': item['email']?.toString() ?? '',
              'full_address': addressParts.join(', '),
              'door_no': item['door_no']?.toString() ?? '',
              'building': item['building']?.toString() ?? '',
              'street': item['street']?.toString() ?? '',
              'area': item['area']?.toString() ?? '',
              'city': item['city']?.toString() ?? '',
              'state': item['state']?.toString() ?? '',
              'zip_code': item['zip_code']?.toString() ?? '',
              'country': item['Country']?.toString() ?? '',
              'original_data': item,
            };
          }).where((client) => 
            client['client_name'] != 'N/A' && 
            client['client_name']!.toString().isNotEmpty &&
            client['Ref_id']!.toString().isNotEmpty
          ).toList();
          isLoadingClients = false;
        });
        
        debugPrint('✅ Successfully loaded ${clientList.length} clients from API');
        debugPrint('First processed client: ${clientList.isNotEmpty ? clientList.first : 'None'}');
        
      } else {
        debugPrint('⚠️ No clients found in API response');
        setState(() {
          clientList = [];
          isLoadingClients = false;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No clients available. Please contact support.'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
      
    } catch (e, stackTrace) {
      debugPrint('❌ Error loading client list: $e');
      debugPrint('Stack trace: $stackTrace');
      
      setState(() {
        clientList = [];
        isLoadingClients = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading clients: ${e.toString().length > 100 ? e.toString().substring(0, 100) + '...' : e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _loadClients,
            ),
          ),
        );
      }
    }
  }

  // *** CORRECTED: Helper method to clean phone numbers from API ***
  String _cleanPhoneFromAPI(String phone) {
    if (phone.isEmpty || phone == 'null' || phone == '00') return '';
    
    // Remove all non-digits
    String cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
    
    // Remove country codes (91 for India, 971 for UAE, etc.)
    if (cleaned.startsWith('91') && cleaned.length > 10) {
      cleaned = cleaned.substring(2);
    } else if (cleaned.startsWith('971') && cleaned.length > 10) {
      cleaned = cleaned.substring(3);
    }
    
    // Take only first 10 digits if longer (for Indian numbers)
    if (cleaned.length > 10) {
      cleaned = cleaned.substring(0, 10);
    }
    
    // Validate length (should be 9-10 digits)
    if (cleaned.length < 9) return '';
    
    return cleaned;
  }

  /// Shows a prominent disclosure dialog to the user.
  /// Returns `true` if the user accepts, `false` otherwise.
  Future<bool> _showLocationDisclosure(BuildContext context) async {
    // Use 'await' to wait for the dialog to be closed.
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // User must make a choice
      builder: (context) => AlertDialog(
        title: const Text("Background Location Access"),
        content: const Text(
          "Fresa Sales collects location data to automatically tag your call entries with accurate coordinates. This feature works even when the app is in the background or closed.\n\nThis data is essential for logging sales activities and will not be used for any other purpose."
        ),
        actions: [
          TextButton(
            child: const Text("DECLINE"),
            onPressed: () => Navigator.of(context).pop(false), // Return false when declined
          ),
          ElevatedButton(
            child: const Text("ACCEPT"),
            onPressed: () => Navigator.of(context).pop(true), // Return true when accepted
          ),
        ],
      ),
    );

    // If the dialog is dismissed somehow without a choice, default to false.
    return result ?? false;
  }

  // UPDATED METHOD with Prominent Disclosure Logic
  Future<void> _initLocation() async {
    if (!mounted) return;

    try {
      // 1. Check the current permission status
      PermissionStatus status = await Permission.location.status;

      // 2. If permission is denied, show the disclosure dialog first
      if (status.isDenied) {
        // Show the prominent disclosure and wait for the user's choice
        final bool userAccepted = await _showLocationDisclosure(context);

        // If the user did not accept, do not proceed with the permission request.
        if (!userAccepted) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location permission is required to log call entries.'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return; // Exit the function
        }
        
        // 3. If the user accepted the disclosure, THEN request the permission.
        status = await Permission.location.request();
      }
      
      // 4. Handle permanently denied status (guide user to settings)
      if (status.isPermanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Location permission is permanently denied. Please enable it from app settings.'),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: openAppSettings,
              ),
            ),
          );
        }
        return;
      }

      // 5. If permission is granted, proceed to get the location
      if (status.isGranted) {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Please enable location services on your device.')),
            );
            await Geolocator.openLocationSettings();
          }
          return;
        }

        try {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 10),
          );
          
          if (mounted) {
            controllers["latitude"]?.text = position.latitude.toStringAsFixed(6);
            controllers["longitude"]?.text = position.longitude.toStringAsFixed(6);
            debugPrint('✅ Location obtained: ${position.latitude}, ${position.longitude}');
          }
        } catch (e) {
          debugPrint("❌ Location Error: $e");
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Could not get your current location. Please try again.'),
                action: SnackBarAction(
                  label: 'Retry',
                  onPressed: _initLocation,
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Location initialization error: $e');
    }
  }

  Future<void> _pickDate(String key) async {
    if (!mounted) return;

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
              onSurface: const Color(0xFF212121), 
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null && mounted) {
      String formattedDate = DateFormat('dd-MMM-yy').format(pickedDate).toUpperCase();
      controllers[key]?.text = formattedDate;
      _validateFieldRealTime(key, formattedDate);
    }
  }

  bool isError(String key) => errorFields.contains(key);

  // *** CORRECTED: Auto-fill with proper Ref_id handling ***
  void _onClientSelected(String? selectedClientName) {
    if (selectedClientName == null || selectedClientName.isEmpty) return;

    debugPrint('=== CLIENT SELECTION ===');
    debugPrint('Selected client name: $selectedClientName');

    // Find the selected client data
    Map<String, dynamic>? clientData;
    try {
      for (var client in clientList) {
        if (client['client_name']?.toString() == selectedClientName) {
          clientData = client;
          break;
        }
      }
    } catch (e) {
      debugPrint('❌ Error finding client: $e');
      return;
    }

    if (clientData == null) {
      debugPrint('⚠️ Client not found: $selectedClientName');
      return;
    }

    debugPrint('✅ Found client data: $clientData');
    debugPrint('Ref_id (will be sent as client_id to database): ${clientData['Ref_id']}');

    // Get phone number (prefer mobile, fallback to phone)
    String contactPhone = '';
    String? mobile = clientData['mobile']?.toString();
    String? phone = clientData['phone']?.toString();
    
    if (mobile != null && mobile.isNotEmpty && mobile != 'null' && mobile != '00') {
      contactPhone = mobile;
    } else if (phone != null && phone.isNotEmpty && phone != 'null' && phone != '00') {
      contactPhone = phone;
    }

    // Use the pre-built full address
    String address = clientData['full_address']?.toString().toUpperCase() ?? '';

    setState(() {
      selectedClient = clientData;
      controllers['client_name']?.text = selectedClientName.toUpperCase();

      // Leave Contact Name BLANK as requested
      controllers['client_contact_name']?.text = '';
      
      // Auto-fill address and phone
      controllers['client_address']?.text = address;
      
      if (contactPhone.isNotEmpty) {
        phoneController.text = contactPhone;
        fullPhoneNumber = "+91$contactPhone"; // Default to India code
        debugPrint('✅ Auto-filled phone: $contactPhone');
      } else {
        phoneController.clear();
        fullPhoneNumber = "";
        debugPrint('⚠️ No valid phone number found for client');
      }

      debugPrint('✅ Client Contact Name left BLANK as requested');
      debugPrint('✅ Auto-filled address: $address');

      // Clear errors for client_name
      _clearFieldError('client_name');
      if (contactPhone.isNotEmpty) {
        _clearFieldError('client_contact_no');
      }
    });

    // Validate auto-filled fields after a short delay
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        _validateFieldRealTime('client_name', selectedClientName);
        if (phoneController.text.isNotEmpty) {
          _validateFieldRealTime('client_contact_no', phoneController.text);
        }
      }
    });

    // Show success message
    if (mounted) {
      String message = 'Client "$selectedClientName" selected';
      if (contactPhone.isNotEmpty || address.isNotEmpty) {
        message += ' and details auto-filled';
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _clearFieldError(String fieldKey) {
    setState(() {
      errorFields.remove(fieldKey);
      fieldErrors.remove(fieldKey);
    });
  }

  // *** CORRECTED: Add Call with proper client_id mapping from Ref_id ***
  Future<void> _addCall() async {
    bool hasValidationErrors = false;
    
    for (String field in mandatoryFields) {
      String value = '';
      if (field == 'client_contact_no') {
        value = phoneController.text;
      } else {
        value = controllers[field]?.text ?? '';
      }
      
      String? error = _validateField(field, value);
      if (error != null) {
        _setFieldError(field, error);
        hasValidationErrors = true;
      }
    }

    if (hasValidationErrors) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.error, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Please fill the mandatory fields')),
            ],
          ),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    final dataService = widget.dataService;
    
    // *** ENHANCED: Verify session before submission ***
    debugPrint('=== SESSION VERIFICATION BEFORE CALL SUBMISSION ===');
    await dataService.loadSession();
    debugPrint('Session valid after reload: ${dataService.hasValidSession}');
    debugPrint('Employee ID: ${dataService.empSalespersonId}');
    
    if (!dataService.hasValidSession) {
      debugPrint('❌ Session is invalid - redirecting to login');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.warning, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Session expired. Please login again.')),
            ],
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
      
      // Redirect to login
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/login');
      }
      return;
    }
    
    final Map<String, dynamic> payload = {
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

    // *** CORRECTED: Map Ref_id to client_id field ***
    if (selectedClient != null && selectedClient!['Ref_id']?.toString().isNotEmpty == true) {
      String refId = selectedClient!['Ref_id'].toString();
      payload['client_id'] = refId; // ✅ Use client_id field with Ref_id value
      debugPrint('✅ Including client_id with Ref_id value: "$refId"');
    } else {
      debugPrint('⚠️ No Ref_id available');
      debugPrint('Selected client: $selectedClient');
      debugPrint('Client name from controller: "${controllers['client_name']?.text}"');
      
      // Show warning to user but allow submission
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.warning, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Please select a client from the dropdown list for better data tracking.')),
            ],
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 3),
        ),
      );
    }

    debugPrint('=== CORRECTED CALL SUBMISSION PAYLOAD ===');
    debugPrint('Session valid: ${dataService.hasValidSession}');
    debugPrint('Employee ID: "${dataService.empSalespersonId}"');
    debugPrint('client_id (using Ref_id): "${payload['client_id'] ?? 'NOT PROVIDED'}"');
    debugPrint('Client name: "${payload['client_name']}"');
    debugPrint('Payload keys: ${payload.keys.toList()}');
    debugPrint('Full payload: $payload');
    debugPrint('=========================================');

    setState(() => isLoading = true);
    
    try {
      final result = await dataService.addCall(payload);

      setState(() => isLoading = false);

      if (result['success'] == true) {
        debugPrint('✅ Call submitted successfully');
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
        debugPrint('❌ Call submission failed: ${result['message']}');
        String errorMessage = result['message'] ?? 'Failed to save call';
        
        // *** ENHANCED: Better error handling ***
        if (result['type'] == 'session_error' || 
            result['message']?.toString().toLowerCase().contains('unauthorized') == true ||
            result['message']?.toString().toLowerCase().contains('session') == true) {
          errorMessage = 'Session expired. Please login again.';
          
          // Auto-redirect to login on session error
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              Navigator.pushReplacementNamed(context, '/login');
            }
          });
          
        } else if (result['type'] == 'validation_error') {
          errorMessage = 'Validation error: ${result['message']}';
        } else if (result['message']?.toString().toLowerCase().contains('client') == true) {
          errorMessage = 'Client reference not found. Please select a client from the dropdown and try again.';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(child: Text(errorMessage)),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
            action: result['message']?.toString().toLowerCase().contains('client') == true 
                ? null 
                : SnackBarAction(
                    label: 'Retry',
                    textColor: Colors.white,
                    onPressed: _addCall,
                  ),
          ),
        );
      }
    } catch (e, stackTrace) {
      setState(() => isLoading = false);
      
      debugPrint('❌ Add Call Exception: $e');
      debugPrint('Stack trace: $stackTrace');
      
      // Check if it's a 401/session error
      if (e.toString().contains('401') || e.toString().toLowerCase().contains('unauthorized')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.warning, color: Colors.white),
                SizedBox(width: 8),
                Expanded(child: Text('Session expired. Redirecting to login...')),
              ],
            ),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
        
        // Auto-redirect to login
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.pushReplacementNamed(context, '/login');
          }
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.wifi_off, color: Colors.white),
                SizedBox(width: 8),
                Expanded(child: Text('Network error: Please check your connection and try again')),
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
    errorFields.clear();
    fieldErrors.clear();
    
    try {
      for (var c in controllers.values) {
        c.dispose();
      }
      controllers.clear();
      phoneController.dispose();
    } catch (e) {
      debugPrint('Error disposing controllers: $e');
    }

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
        color: isError ? Colors.red : const Color(0xFF757575),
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
          color: isError ? Colors.red : const Color(0xFF757575), 
          width: isError ? 1.5 : 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? Colors.red : Colors.blue[900]!, 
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
    bool isCallActivityField = key == "call_activity"; 

    Widget buildLabel(String label, bool isMandatory) {
      return RichText(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: errorFields.contains(key) ? Colors.red : const Color(0xFF212121), 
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
                setState(() {
                  String trimmedValue = value.trim();
                  if (trimmedValue.isNotEmpty) {
                    fullPhoneNumber = "+91$trimmedValue"; 
                  } else {
                    fullPhoneNumber = "";
                  }
                });
                _validateFieldRealTime(key, value);
              },
              onSubmitted: (value) => _validateFieldRealTime(key, value),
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
              items: isLoadingCallActivities 
                  ? []
                  : callActivityOptions.map((Map<String, String> activity) {
                      return DropdownMenuItem<String>(
                        value: activity['value'],
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            activity['display'] ?? '',
                            style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                        ),
                      );
                    }).toList(),
              onChanged: isLoadingCallActivities ? null : (String? newValue) {
                debugPrint('Call activity selected: $newValue');
                controllers[key]?.text = newValue ?? '';
                _validateFieldRealTime(key, newValue ?? '');
              },
              hint: isLoadingCallActivities 
                  ? const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Loading activities...',
                          style: TextStyle(color: Color(0xFF757575), fontSize: 14),
                        ),
                      ],
                    )
                  : Text(
                      callActivityOptions.isEmpty 
                          ? 'No activities available'
                          : 'Select Call Activity',
                      style: const TextStyle(color: Color(0xFF757575), fontSize: 14),
                    ),
              isExpanded: true,
              icon: Icon(
                Icons.arrow_drop_down,
                color: hasError ? Colors.red : const Color(0xFF757575),
              ),
              menuMaxHeight: 300, 
            ),
          ],
        ),
      );
    }
    
    // Client Name Field - Shows only client names
    if (isClientNameField) {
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
              items: isLoadingClients 
                  ? []
                  : clientList.map((Map<String, dynamic> client) {
                      return DropdownMenuItem<String>(
                        value: client['client_name']?.toString(),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            client['client_name']?.toString() ?? 'N/A',
                            style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      );
                    }).toList(),
              onChanged: isLoadingClients ? null : _onClientSelected,
              hint: isLoadingClients 
                  ? const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Loading clients...',
                          style: TextStyle(color: Color(0xFF757575), fontSize: 14),
                        ),
                      ],
                    )
                  : Text(
                      clientList.isEmpty 
                          ? 'No clients available'
                          : 'Select Client',
                      style: const TextStyle(color: Color(0xFF757575), fontSize: 14),
                    ),
              isExpanded: true,
              icon: Icon(
                Icons.arrow_drop_down,
                color: hasError ? Colors.red : const Color(0xFF757575),
              ),
              menuMaxHeight: 300, 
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
                    String upperVal = val.toUpperCase();
                    controllers[key]!.value = controllers[key]!.value.copyWith(
                      text: upperVal,
                      selection: TextSelection.collapsed(offset: upperVal.length),
                    );
                    _validateFieldRealTime(key, upperVal);
                  }
                : (val) {
                    _validateFieldRealTime(key, val);
                  },
            onSubmitted: (val) => _validateFieldRealTime(key, val),
            style: const TextStyle(fontSize: 14, color: Color(0xFF212121)), 
            decoration: _inputDecoration(
              isError: hasError,
              errorText: errorText,
              suffixIcon: isDateField
                  ? IconButton(
                      icon: Icon(
                        Icons.calendar_today, 
                        size: 18,
                        color: hasError ? Colors.red : const Color(0xFF757575), 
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
      backgroundColor: const Color(0xFFE3F2FD), 
      body: Stack(
        children: [
          isLoading
              ? Center(child: CircularProgressIndicator(color: Colors.blue[900]))
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 50),
                    child: Column(
                      children: [
                        Container(
                          color: Colors.blue[900], 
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
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: padding, vertical: 8),
                          child: const Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Call Entry',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF212121)), 
                            ),
                          ),
                        ),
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
                                      backgroundColor: _isFormValid() 
                                          ? const Color(0xFF4CAF50)  
                                          : const Color(0xFFB2EBF2), 
                                      foregroundColor: _isFormValid() 
                                          ? Colors.white 
                                          : const Color(0xFF212121),
                                      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                      elevation: _isFormValid() ? 4 : 2,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: (isLoading || isLoadingCallActivities || isLoadingClients) 
                                        ? null 
                                        : _addCall,
                                    child: isLoading
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2, 
                                                color: Colors.white), 
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (_isFormValid())
                                                const Icon(Icons.check_circle, size: 18)
                                              else
                                                const Icon(Icons.edit, size: 18),
                                              const SizedBox(width: 8),
                                              Text(_isFormValid() ? 'Save Call' : 'Save'),
                                            ],
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                
                                // Error display
                                if (!_isFormValid() && (errorFields.isNotEmpty))
                                  Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.symmetric(horizontal: 20),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.red.withOpacity(0.3)),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Row(
                                          children: [
                                            Icon(Icons.error_outline, color: Colors.red, size: 16),
                                            SizedBox(width: 6),
                                            Text(
                                              'Please fix the following errors:',
                                              style: TextStyle(
                                                color: Colors.red,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        ...fieldErrors.entries.map((error) => Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 2),
                                          child: Text(
                                            '• ${error.value}',
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontSize: 11,
                                            ),
                                          ),
                                        )),
                                      ],
                                    ),
                                  ),
                                
                                // Success indicator
                                if (_isFormValid())
                                  Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.symmetric(horizontal: 20),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.green.withOpacity(0.3)),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.check_circle, color: Colors.green, size: 16),
                                        SizedBox(width: 6),
                                        Text(
                                          'Form is complete and ready to submit!',
                                          style: TextStyle(
                                            color: Colors.green,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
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
                style: TextStyle(fontSize: 11, color: Color(0xFF424242)), 
              ),
            ),
          ),
        ],
      ),
    );
  }
}