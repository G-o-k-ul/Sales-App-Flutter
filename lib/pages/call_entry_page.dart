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
  
  // *** UPDATED: Client LOV Integration ***
  List<Map<String, dynamic>> clientLovList = [];
  Map<String, dynamic>? selectedClient;
  bool isLoadingClientLov = false;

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
    _initLocation();
    _loadClientLov(); // Load Client LOV instead of regular clients
    _loadCallActivities();
    controllers['call_date']?.text =
        DateFormat('dd-MMM-yy').format(DateTime.now()).toUpperCase();
  }

  void _initializeControllers() {
    for (var key in callBodyTemplate.keys) {
      controllers[key] = TextEditingController();
    }
    setState(() => isLoading = false);
  }
  
  String? _validateField(String fieldKey, String value) {
    if (mandatoryFields.contains(fieldKey)) {
      if (fieldKey == 'client_contact_no') {
        if (phoneController.text.trim().isEmpty) {
          return 'Client Contact Number is required';
        }
        String cleanPhone = phoneController.text.trim().replaceAll(RegExp(r'[^\d]'), '');
        if (cleanPhone.length < 10) {
          return 'Please enter a valid 10-digit phone number';
        }
        if (cleanPhone.length > 10 && !cleanPhone.startsWith('91')) {
          return 'Please enter a valid phone number';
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
        debugPrint('Sample display name: ${apiData.first['sca_display_name']}');
        debugPrint('Sample return value: ${apiData.first['sca_return_value']}');
        
        setState(() {
          callActivityOptions = apiData.map<Map<String, String>>((item) {
            final displayName = item['sca_display_name']?.toString() ?? 'N/A';
            final returnValue = item['sca_return_value']?.toString() ?? 'N/A';
            
            debugPrint('Mapping: $displayName -> $returnValue');
            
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

  // *** NEW: Load Client LOV Data ***
  Future<void> _loadClientLov() async {
    setState(() => isLoadingClientLov = true);
    
    try {
      final dataService = widget.dataService;
      await dataService.loadSession();
      
      debugPrint('=== STARTING CLIENT LOV LOAD ===');
      debugPrint('Session valid: ${dataService.hasValidSession}');
      
      final lovData = await dataService.getClientListLov();
      
      debugPrint('=== CLIENT LOV API RESPONSE ===');
      debugPrint('Total clients received: ${lovData.length}');
      
      if (lovData.isNotEmpty) {
        debugPrint('First client structure: ${lovData.first}');
        debugPrint('Sample client name: ${lovData.first['Client_name'] ?? lovData.first['client_name']}');
        debugPrint('Sample client ID: ${lovData.first['client_id']}');
        
        setState(() {
          clientLovList = lovData.map((item) {
            return {
              'client_id': item['client_id'],
              'client_name': item['Client_name'] ?? item['client_name'] ?? 'N/A',
              'original_data': item,
            };
          }).where((client) => 
            client['client_name'].toString() != 'N/A' && 
            client['client_id'] != null
          ).toList();
          isLoadingClientLov = false;
        });
        
        debugPrint('✅ Successfully loaded ${clientLovList.length} clients from LOV');
        
      } else {
        debugPrint('⚠️ No clients found in LOV API response');
        setState(() {
          clientLovList = [];
          isLoadingClientLov = false;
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
      debugPrint('❌ Error loading client LOV: $e');
      debugPrint('Stack trace: $stackTrace');
      
      setState(() {
        clientLovList = [];
        isLoadingClientLov = false;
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
              onPressed: _loadClientLov,
            ),
          ),
        );
      }
    }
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
      debugPrint('✅ Location obtained: ${position.latitude}, ${position.longitude}');
    } catch (e) {
      debugPrint("❌ Location Error: $e");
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
              onSurface: const Color(0xFF212121), 
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      String formattedDate = DateFormat('dd-MMM-yy').format(pickedDate).toUpperCase();
      controllers[key]?.text = formattedDate;
      _validateFieldRealTime(key, formattedDate);
    }
  }

  bool isError(String key) => errorFields.contains(key);

  // *** UPDATED: Add Call with Client Validation ***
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
    
    // *** UPDATED: Include client_id in payload if available ***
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

    // Add client_id if a client was selected from LOV
    if (selectedClient != null && selectedClient!['client_id'] != null) {
      payload['client_id'] = selectedClient!['client_id'];
      debugPrint('✅ Including client_id in payload: ${selectedClient!['client_id']}');
    }

    debugPrint('=== CALL SUBMISSION PAYLOAD ===');
    debugPrint('Session valid: ${dataService.hasValidSession}');
    debugPrint('Employee ID: ${dataService.empSalespersonId}');
    debugPrint('client_contact_no: "${payload['client_contact_no']}"');
    debugPrint('phoneController.text: "${phoneController.text}"');
    debugPrint('call_activity: "${payload['call_activity']}"');
    debugPrint('sales_person_remarks: "${payload['sales_person_remarks']}"');
    debugPrint('client_id: "${payload['client_id'] ?? 'Not provided'}"');
    debugPrint('Full payload: $payload');
    debugPrint('===============================');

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
        
        // Handle specific error types
        if (result['type'] == 'session_error') {
          errorMessage = 'Session expired. Please login again.';
        } else if (result['type'] == 'validation_error') {
          errorMessage = 'Validation error: ${result['message']}';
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
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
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
    
    // *** UPDATED: Client Name Field as Dropdown like Call Activity ***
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
              items: isLoadingClientLov 
                  ? []
                  : clientLovList.map((Map<String, dynamic> client) {
                      return DropdownMenuItem<String>(
                        value: client['client_name']?.toString(),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            client['client_name']?.toString() ?? 'N/A',
                            style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          ),
                        ),
                      );
                    }).toList(),
              onChanged: isLoadingClientLov ? null : (String? selectedClientName) {
                if (selectedClientName != null) {
                  // Find the selected client data
                  final clientData = clientLovList.firstWhere(
                    (client) => client['client_name'] == selectedClientName,
                    orElse: () => {},
                  );
                  
                  debugPrint('Client selected from dropdown: $selectedClientName');
                  debugPrint('Client data: $clientData');
                  
                  setState(() {
                    selectedClient = clientData;
                    controllers[key]?.text = selectedClientName.toUpperCase();
                    
                    // Clear other fields - user will need to fill them manually
                    controllers['client_contact_name']?.clear();
                    controllers['client_address']?.clear();
                    phoneController.clear();
                    fullPhoneNumber = '';
                    
                    // Clear errors for client_name
                    errorFields.remove('client_name');
                    fieldErrors.remove('client_name');
                  });

                  Future.delayed(const Duration(milliseconds: 100), () {
                    _validateFieldRealTime(key, selectedClientName);
                  });

                  // Show a message indicating user needs to fill contact details
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Client "$selectedClientName" selected. Please fill in contact details.'),
                        backgroundColor: Colors.blue,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                }
              },
              hint: isLoadingClientLov 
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
                      clientLovList.isEmpty 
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
                                    onPressed: (isLoading || isLoadingCallActivities || isLoadingClientLov) 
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
                                              Text(_isFormValid() ? 'Save' : 'Save'),
                                            ],
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 10),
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
