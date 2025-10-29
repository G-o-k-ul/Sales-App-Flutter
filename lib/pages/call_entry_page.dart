// File: lib/pages/call_entry_page.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:provider/provider.dart';
import '../services/data_service.dart';

class CallEntryPage extends StatefulWidget {
  final DataService dataService;

  const CallEntryPage({super.key, required this.dataService});

  @override
  State<CallEntryPage> createState() => _CallEntryPageState();
}

class _CallEntryPageState extends State<CallEntryPage> {
  final Map<String, TextEditingController> controllers = {};
  final TextEditingController phoneController = TextEditingController();
  final Set<String> errorFields = {};
  final Map<String, String> fieldErrors = {}; // For specific field errors
  bool isLoading = true;
  String fullPhoneNumber = "";
  String selectedCountryCode = "IN";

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
    controllers['call_date']?.text =
        DateFormat('dd-MMM-yy').format(DateTime.now()).toUpperCase();
  }

  void _initializeControllers() {
    for (var key in callBodyTemplate.keys) {
      controllers[key] = TextEditingController();
    }
    setState(() => isLoading = false);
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
              onSurface: Color(0xFF212121), // Charcoal Gray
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
        String phoneText = phoneController.text.trim();
        if (phoneText.isEmpty || fullPhoneNumber.trim().isEmpty) {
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
    debugPrint('selectedCountryCode: "$selectedCountryCode"');
    debugPrint('sales_person_remarks: "${payload['sales_person_remarks']}"');
    debugPrint('Full payload: $payload');
    debugPrint('===================');

    setState(() => isLoading = true);
    
    try {
      bool success = await dataService.addCall(payload);

      setState(() => isLoading = false);

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(child: Text('Call created successfully')),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pop(context, {'success': true, ...payload});
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                const Expanded(child: Text('Failed to save call')),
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
          content: Row(
            children: [
              const Icon(Icons.wifi_off, color: Colors.white),
              const SizedBox(width: 8),
              const Expanded(child: Text('Network error: Please check your connection')),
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
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        color: isError ? Colors.red : Color(0xFF757575), // Medium Gray
        fontSize: 12
      ),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: Color(0xFF757575)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? Colors.red : Color(0xFF757575), // Medium Gray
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      errorText: errorText,
      errorStyle: const TextStyle(color: Colors.red, fontSize: 11),
      suffixIcon: suffixIcon,
      isDense: true,
    );
  }

  Widget buildField(String key) {
    bool readOnlyField = key == "latitude" || key == "longitude";
    bool isDateField = key == "call_date";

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
            color: errorFields.contains(key) ? Colors.red : Color(0xFF212121), // Charcoal Gray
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
            IntlPhoneField(
              controller: phoneController,
              initialCountryCode: selectedCountryCode,
              decoration: _inputDecoration(
                isError: hasError,
                errorText: errorText,
              ),
              onChanged: (phone) {
                fullPhoneNumber = phone.completeNumber;
                selectedCountryCode = phone.countryISOCode;
                
                // Clear error when user starts typing
                if (hasError) {
                  setState(() {
                    errorFields.remove(key);
                    fieldErrors.remove(key);
                  });
                }
                debugPrint('Phone changed: ${phone.completeNumber} (Country: ${phone.countryISOCode})');
              },
              onCountryChanged: (country) {
                selectedCountryCode = country.code;
                String phoneText = phoneController.text.trim();
                if (phoneText.isNotEmpty) {
                  fullPhoneNumber = '+${country.dialCode}$phoneText';
                } else {
                  fullPhoneNumber = '+${country.dialCode}';
                }
                debugPrint('Country changed to: ${country.code} (+${country.dialCode})');
                debugPrint('Updated fullPhoneNumber: $fullPhoneNumber');
              },
              validator: (phone) => null,
              autovalidateMode: AutovalidateMode.disabled,
              showDropdownIcon: true,
              dropdownIconPosition: IconPosition.trailing,
              onSaved: (phone) {
                if (phone != null) {
                  fullPhoneNumber = phone.completeNumber;
                  selectedCountryCode = phone.countryISOCode;
                }
              },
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
            style: TextStyle(fontSize: 14, color: Color(0xFF212121)), // Charcoal Gray text
            decoration: _inputDecoration(
              isError: hasError,
              errorText: errorText,
              suffixIcon: isDateField
                  ? IconButton(
                      icon: Icon(
                        Icons.calendar_today, 
                        size: 18,
                        color: hasError ? Colors.red : Color(0xFF757575), // Medium Gray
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
    double height = MediaQuery.of(context).size.height;
    double padding = width * 0.04;

    return Scaffold(
      backgroundColor: Color(0xFFE3F2FD), // Pastel Sky Blue background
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
                          child: Align(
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
                                      backgroundColor: Color(0xFFB2EBF2), // Pastel Teal
                                      foregroundColor: Color(0xFF212121), // Charcoal Gray text
                                      padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                      elevation: 3,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: isLoading ? null : _addCall,
                                    child: isLoading
                                        ? SizedBox(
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
              child: Text(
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
