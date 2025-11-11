import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'dart:async';
import '../services/data_service.dart';

class AppColors {
  static const Color primary = Color(0xFF1565C0);
  static const Color primaryDark = Color(0xFF0D47A1);
  static const Color secondary = Color(0xFF42A5F5);
  static const Color accent = Color(0xFF64B5F6);
  static const Color background = Color(0xFFE3F2FD);
  static const Color surface = Color(0xFFE1F4FD);
  static const Color cardBorder = Color(0xFFB3E5FC);
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF546E7A);
  static const Color error = Color(0xFFE53935);
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFF9800);
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    return TextEditingValue(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}

/// Country detection service with better phone code validation
class CountryDetectionService {
  static const String _nominatimUrl = 'https://nominatim.openstreetmap.org/search';
  static const String _restCountriesUrl = 'https://restcountries.com/v3.1';
  static final Map<String, Map<String, String>> _cache = {};
  
  static Future<Map<String, String>?> getCountryInfoFromCity(String cityName) async {
    if (cityName.trim().isEmpty) return null;
    
    final cacheKey = cityName.toLowerCase().trim();
    if (_cache.containsKey(cacheKey)) {
      return _cache[cacheKey];
    }
    
    try {
      final countryName = await _getCountryFromCity(cityName);
      if (countryName == null) return null;
      
      final phoneCode = await _getPhoneCodeFromCountry(countryName);
      if (phoneCode == null) return null;
      
      final countryInfo = {
        'country': countryName,
        'phoneCode': phoneCode,
      };
      
      _cache[cacheKey] = countryInfo;
      return countryInfo;
      
    } on TimeoutException catch (e) {
      return null;
    } catch (e) {
      return null;
    }
  }
  
  static Future<String?> _getCountryFromCity(String cityName) async {
    try {
      final encodedCity = Uri.encodeComponent(cityName);
      final url = '$_nominatimUrl?q=$encodedCity&format=json&limit=1&addressdetails=1';
      
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Accept': 'application/json',
          'User-Agent': 'FresaSalesApp/1.0',
        },
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        
        if (data.isNotEmpty && data[0]['address'] != null) {
          final address = data[0]['address'];
          final country = address['country']?.toString();
          
          if (country != null && country.isNotEmpty) {
            return country;
          }
        }
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }
  
  static Future<String?> _getPhoneCodeFromCountry(String countryName) async {
    try {
      final encodedCountry = Uri.encodeComponent(countryName);
      final url = '$_restCountriesUrl/name/$encodedCountry?fields=idd,cca2';
      
      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 8));
      
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        
        if (data.isNotEmpty) {
          final country = data[0];
          
          if (country['idd'] != null) {
            final idd = country['idd'];
            final root = idd['root']?.toString() ?? '';
            final suffixes = idd['suffixes'] as List<dynamic>?;
            
            if (root.isNotEmpty && suffixes?.isNotEmpty == true) {
              String cleanRoot = root.replaceFirst('+', '');
              String suffix = suffixes!.first.toString();
              String phoneCode = cleanRoot + suffix;
              
              if (_isValidPhoneCode(phoneCode)) {
                return phoneCode;
              }
            }
          }
          
          final cca2 = country['cca2']?.toString();
          if (cca2 != null) {
            final knownCode = _getKnownPhoneCode(cca2, countryName);
            if (knownCode != null) {
              return knownCode;
            }
          }
        }
      }
      
      final fallbackCode = _getCriticalCountryCode(countryName);
      if (fallbackCode != null) {
        return fallbackCode;
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }

  static bool _isValidPhoneCode(String phoneCode) {
    if (phoneCode.isEmpty || phoneCode.length > 4) return false;
    if (!RegExp(r'^\d{1,4}$').hasMatch(phoneCode)) return false;
    
    final code = int.tryParse(phoneCode);
    if (code == null || code < 1 || code > 9999) return false;
    if (code == 246) return false;
    
    return true;
  }

  static String? _getKnownPhoneCode(String iso2Code, String countryName) {
    const Map<String, String> isoToPhone = {
      'IN': '91',
      'AE': '971',
      'SA': '966',
      'QA': '974',
      'KW': '965',
      'BH': '973',
      'OM': '968',
      'US': '1',
      'GB': '44',
      'CA': '1',
      'AU': '61',
      'SG': '65',
      'MY': '60',
      'TH': '66',
      'PH': '63',
      'ID': '62',
      'CN': '86',
      'JP': '81',
      'KR': '82',
    };
    
    return isoToPhone[iso2Code];
  }

  static String? _getCriticalCountryCode(String countryName) {
    const Map<String, String> criticalMappings = {
      'India': '91',
      'United Arab Emirates': '971',
      'Saudi Arabia': '966',
      'Qatar': '974',
      'Kuwait': '965',
      'Bahrain': '973',
      'Oman': '968',
      'United States': '1',
      'United States of America': '1',
    };
    
    return criticalMappings[countryName];
  }
  
  static Future<String?> detectCountryFromBranch(String branchName) async {
    final info = await getCountryInfoFromCity(branchName);
    return info?['country'];
  }
  
  static Future<String?> getPhoneCodeFromCity(String cityName) async {
    final info = await getCountryInfoFromCity(cityName);
    return info?['phoneCode'];
  }
  
  static void clearCache() {
    _cache.clear();
  }
}

class ClientCreatePage extends StatefulWidget {
  final DataService dataService;

  const ClientCreatePage({super.key, required this.dataService});

  @override
  State<ClientCreatePage> createState() => _ClientCreatePageState();
}

class _ClientCreatePageState extends State<ClientCreatePage> {
  final Map<String, TextEditingController> controllers = {};
  final Set<String> errorFields = {};
  final Map<String, String> fieldErrors = {}; 
  String fullMobileNumber = "";
  String fullPhoneNumber = "";
  
  static const String recordStatus = "PENDING";
  
  bool isLoading = false;
  bool gstRegistered = false;
  bool rcmApplicable = false;
  String? selectedCountryName = "India"; 
  String selectedCountryCode = "91";
  
  String? detectedCountry;
  String? detectedPhoneCode;
  bool isDetectingCountry = false;

  // List of available countries for dropdown selection
  final Map<String, String> availableCountries = {
    'India': '91',
    'United Arab Emirates': '971',
    'Saudi Arabia': '966',
    'Qatar': '974',
    'Kuwait': '965',
    'Bahrain': '973',
    'Oman': '968',
    'United States': '1',
    'United Kingdom': '44',
    'Canada': '1',
    'Australia': '61',
    'Singapore': '65',
    'Malaysia': '60',
    'Thailand': '66',
    'Philippines': '63',
    'Indonesia': '62',
    'China': '86',
    'Japan': '81',
    'South Korea': '82',
    'Pakistan': '92',
    'Bangladesh': '880',
    'Sri Lanka': '94',
    'Nepal': '977',
    'Myanmar': '95',
    'Vietnam': '84',
    'Egypt': '20',
    'Turkey': '90',
    'Brazil': '55',
    'Mexico': '52',
    'Argentina': '54',
    'South Africa': '27',
    'Nigeria': '234',
    'Kenya': '254',
    'Morocco': '212',
    'Germany': '49',
    'France': '33',
    'Italy': '39',
    'Spain': '34',
    'Netherlands': '31',
    'Belgium': '32',
    'Switzerland': '41',
    'Austria': '43',
    'Sweden': '46',
    'Norway': '47',
    'Denmark': '45',
    'Finland': '358',
    'Poland': '48',
    'Czech Republic': '420',
    'Hungary': '36',
    'Portugal': '351',
    'Greece': '30',
    'Israel': '972',
    'Jordan': '962',
    'Lebanon': '961',
    'Cyprus': '357',
    'Russia': '7',
    'Ukraine': '380',
    'Romania': '40',
    'Bulgaria': '359',
    'Serbia': '381',
    'Croatia': '385',
    'Slovenia': '386',
    'Slovakia': '421',
    'Estonia': '372',
    'Latvia': '371',
    'Lithuania': '370',
    'Ireland': '353',
    'Iceland': '354',
    'Luxembourg': '352',
    'Malta': '356',
  };

  String _getIsoCodeForIntlField(String countryName) {
    const Map<String, String> countryToIsoMapping = {
      'India': 'IN',
      'United Arab Emirates': 'AE',
      'United States': 'US', 
      'United States of America': 'US',
      'Saudi Arabia': 'SA',
      'Qatar': 'QA',
      'Kuwait': 'KW',
      'Bahrain': 'BH',
      'Oman': 'OM',
      'Singapore': 'SG',
      'Malaysia': 'MY',
      'Thailand': 'TH',
      'Philippines': 'PH',
      'Indonesia': 'ID',
      'United Kingdom': 'GB',
      'Canada': 'CA',
      'Australia': 'AU',
      'Germany': 'DE',
      'France': 'FR',
      'China': 'CN',
      'Japan': 'JP',
      'South Korea': 'KR',
      'Pakistan': 'PK',
      'Bangladesh': 'BD',
      'Sri Lanka': 'LK',
      'Nepal': 'NP',
      'Myanmar': 'MM',
      'Vietnam': 'VN',
      'Egypt': 'EG',
      'Turkey': 'TR',
      'Brazil': 'BR',
      'Mexico': 'MX',
      'Argentina': 'AR',
      'South Africa': 'ZA',
      'Nigeria': 'NG',
      'Kenya': 'KE',
      'Morocco': 'MA',
      'Italy': 'IT',
      'Spain': 'ES',
      'Netherlands': 'NL',
      'Belgium': 'BE',
      'Switzerland': 'CH',
      'Austria': 'AT',
      'Sweden': 'SE',
      'Norway': 'NO',
      'Denmark': 'DK',
      'Finland': 'FI',
      'Poland': 'PL',
      'Czech Republic': 'CZ',
      'Hungary': 'HU',
      'Portugal': 'PT',
      'Greece': 'GR',
      'Israel': 'IL',
      'Jordan': 'JO',
      'Lebanon': 'LB',
      'Cyprus': 'CY',
      'Russia': 'RU',
      'Ukraine': 'UA',
      'Romania': 'RO',
      'Bulgaria': 'BG',
      'Serbia': 'RS',
      'Croatia': 'HR',
      'Slovenia': 'SI',
      'Slovakia': 'SK',
      'Estonia': 'EE',
      'Latvia': 'LV',
      'Lithuania': 'LT',
      'Ireland': 'IE',
      'Iceland': 'IS',
      'Luxembourg': 'LU',
      'Malta': 'MT',
    };
    
    return countryToIsoMapping[countryName] ?? 'IN';
  }

  final Map<String, dynamic> clientBodyTemplate = {
    "Client_Name": "",
    "Contact_Person": "",
    "Door_No": "",
    "Building_Name": "",
    "Street": "",
    "Area": "",
    "City": "",
    "State": "",
    "Country": "",
    "Zip_Code": "",
    "Phone": "",
    "Email": "",
    "Mobile": "",
    "VAT_No": "",
    "Remarks": ""
  };
  
  final Map<String, String> fieldLabels = {
    'Client_Name': 'Client Name',
    'Contact_Person': 'Contact Person',
    'Door_No': 'Door No',
    'Building_Name': 'Building Name',
    'Street': 'Street',
    'Area': 'Area',
    'City': 'City',
    'State': 'State',
    'Country': 'Country',
    'Zip_Code': 'Zip Code',
    'Phone': 'Phone',
    'Email': 'Email',
    'Mobile': 'Mobile',
    'VAT_No': 'VAT No',
    'Remarks': 'Remarks',
    'GSTIN': 'GSTIN',
  };

  @override
  void initState() {
    super.initState();
    for (var key in clientBodyTemplate.keys) {
      controllers[key] = TextEditingController();
    }
    _initializeDefaultCountry();
  }

  void _initializeDefaultCountry() async {
    setState(() {
      isDetectingCountry = true;
    });
    
    final countryInfo = await getDefaultCountryInfoForClient();
    
    setState(() {
      if (countryInfo != null && _isValidCountryInfo(countryInfo)) {
        detectedCountry = countryInfo['country'];
        detectedPhoneCode = countryInfo['phoneCode'];
        selectedCountryName = countryInfo['country'];
        selectedCountryCode = countryInfo['phoneCode']!;
      } else {
        selectedCountryName = "India";
        selectedCountryCode = "91";
      }
      
      controllers["Country"]!.text = selectedCountryCode;
      isDetectingCountry = false;
    });
  }

  bool _isValidCountryInfo(Map<String, String>? countryInfo) {
    if (countryInfo == null) return false;
    
    final country = countryInfo['country'];
    final phoneCode = countryInfo['phoneCode'];
    
    if (country == null || country.trim().isEmpty) return false;
    if (phoneCode == null || phoneCode.trim().isEmpty) return false;
    
    if (!RegExp(r'^\d{1,4}$').hasMatch(phoneCode)) return false;
    
    return true;
  }

  Future<Map<String, String>?> getDefaultCountryInfoForClient() async {
    String? branchName = widget.dataService.branchName;
    
    String? branchCountry = widget.dataService.branchCountry;
    String? userCountry = widget.dataService.userCountry;
    String? empCountry = widget.dataService.empCountry;
    
    if (branchCountry != null && branchCountry.isNotEmpty) {
      final phoneCode = await CountryDetectionService._getPhoneCodeFromCountry(branchCountry);
      if (phoneCode != null) {
        return {'country': branchCountry, 'phoneCode': phoneCode};
      }
    }
    
    if (userCountry != null && userCountry.isNotEmpty) {
      final phoneCode = await CountryDetectionService._getPhoneCodeFromCountry(userCountry);
      if (phoneCode != null) {
        return {'country': userCountry, 'phoneCode': phoneCode};
      }
    }
    
    if (empCountry != null && empCountry.isNotEmpty) {
      final phoneCode = await CountryDetectionService._getPhoneCodeFromCountry(empCountry);
      if (phoneCode != null) {
        return {'country': empCountry, 'phoneCode': phoneCode};
      }
    }
    
    if (branchName != null && branchName.isNotEmpty) {
      final countryInfo = await CountryDetectionService.getCountryInfoFromCity(branchName);
      if (countryInfo != null) {
        return countryInfo;
      }
    }
    
    String fallbackCountry = _getFallbackCountry();
    final phoneCode = await CountryDetectionService._getPhoneCodeFromCountry(fallbackCountry);
    
    return {
      'country': fallbackCountry,
      'phoneCode': phoneCode ?? '91',
    };
  }

  String _getFallbackCountry() {
    String? userName = widget.dataService.userName;
    String? companyName = widget.dataService.companyName;
    
    if (userName != null) {
      final userLower = userName.toLowerCase();
      if (userLower.contains('.ae') || userLower.contains('uae')) {
        return 'United Arab Emirates';
      } else if (userLower.contains('.sa') || userLower.contains('saudi')) {
        return 'Saudi Arabia';
      } else if (userLower.contains('.qa') || userLower.contains('qatar')) {
        return 'Qatar';
      }
    }
    
    if (companyName != null) {
      final companyLower = companyName.toLowerCase();
      if (companyLower.contains('llc') || companyLower.contains('emirates')) {
        return 'United Arab Emirates';
      }
    }
    
    return 'India';
  }

  void _handleCountrySelection(String newCountryName) {
    final phoneCode = availableCountries[newCountryName] ?? '91';
    
    setState(() {
      selectedCountryName = newCountryName;
      selectedCountryCode = phoneCode;
      
      controllers["Country"]!.text = phoneCode;
      
      fullMobileNumber = "";
      fullPhoneNumber = "";
      
      errorFields.remove("Country");
      fieldErrors.remove("Country");
      errorFields.remove("Mobile");
      errorFields.remove("Phone");
      fieldErrors.remove("Mobile");
      fieldErrors.remove("Phone");
    });
  }

  @override
  void dispose() {
    for (var c in controllers.values) c.dispose();
    super.dispose();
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

  Future<bool> _isDuplicateClient(String clientName) async {
    try {
      final clients = await widget.dataService.getClients();
      return clients.any((client) => 
        (client['Client'] ?? client['Client_Name'] ?? '').toString().toLowerCase() == clientName.toLowerCase());
    } catch (e) {
      return false;
    }
  }

  Widget _buildToggleSwitch({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool isMandatory = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              text: label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
                fontSize: 12,
              ),
              children: isMandatory
                  ? const [TextSpan(text: ' *', style: TextStyle(color: AppColors.error))]
                  : [],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                value ? 'YES' : 'NO',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: value ? AppColors.success : AppColors.textSecondary,
                ),
              ),
              GestureDetector(
                onTap: () => onChanged(!value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 50,
                  height: 28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: value ? AppColors.success : Colors.grey.shade300,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 200),
                    alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _createClient() async {
    _clearErrors();

    Map<String, String> mandatoryFields = {
      "Client Name": "Client_Name",
      "Contact Person": "Contact_Person",
      "Area": "Area",
      "Country": "Country",
      "Phone": "Phone",
      "Email": "Email",
      "Mobile": "Mobile",
    };

    bool hasValidationErrors = false;
    for (var entry in mandatoryFields.entries) {
      if (entry.value == "Mobile") {
        if (fullMobileNumber.trim().isEmpty) {
          _setFieldError(entry.value, "Mobile number is required");
          hasValidationErrors = true;
        }
      } else if (entry.value == "Phone") {
        if (fullPhoneNumber.trim().isEmpty) {
          _setFieldError(entry.value, "Phone number is required");
          hasValidationErrors = true;
        }
      } else if (entry.value == "Country") {
        if (selectedCountryCode.trim().isEmpty) {
          _setFieldError(entry.value, "Country is required");
          hasValidationErrors = true;
        }
      } else if (controllers[entry.value]?.text.trim().isEmpty ?? true) {
        _setFieldError(entry.value, "${entry.key} is required");
        hasValidationErrors = true;
      }
    }
    
    if (controllers["Email"]?.text.trim().isNotEmpty ?? false) {
      String email = controllers["Email"]!.text.trim();
      bool emailValid = RegExp(r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(email);
      if (!emailValid) {
        _setFieldError("Email", "Please enter a valid email address");
        hasValidationErrors = true;
      }
    }
    
    if (gstRegistered && (controllers["GSTIN"]?.text.trim().isEmpty ?? true)) {
      _setFieldError("GSTIN", "GSTIN is required when GST Registered is enabled");
      hasValidationErrors = true;
    }

    if (hasValidationErrors) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all mandatory fields correctly'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (widget.dataService.empSalespersonId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session error: Sales person information missing. Please logout and login again.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => isLoading = true);
    String clientName = controllers["Client_Name"]!.text.trim();
    bool isDuplicate = await _isDuplicateClient(clientName);
    
    if (isDuplicate) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This client already exists in the system'),
          backgroundColor: AppColors.warning,
          duration: Duration(seconds: 3),
        ),
      );
      _setFieldError("Client_Name", "This client already exists");
      return;
    }

    final int salesPersonId = int.tryParse(widget.dataService.empSalespersonId) ?? 0;
    if (salesPersonId == 0) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid sales person ID. Please logout and login again.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    
    final String finalCountryCode = selectedCountryCode;
    
    final payload = {
      "Client_Name": controllers["Client_Name"]!.text.trim().toUpperCase(),
      "Record_Status": recordStatus,
      "Sales_Person_id": salesPersonId, 
      "Contact_Person": controllers["Contact_Person"]!.text.trim().toUpperCase(),
      "Door_No": controllers["Door_No"]!.text.trim().toUpperCase(),
      "Building_Name": controllers["Building_Name"]!.text.trim().toUpperCase(),
      "Street": controllers["Street"]!.text.trim().toUpperCase(),
      "Area": controllers["Area"]!.text.trim().toUpperCase(),
      "City": controllers["City"]!.text.trim(),
      "State": controllers["State"]!.text.trim(),
      "Country": finalCountryCode,
      "Zip_Code": controllers["Zip_Code"]!.text.trim(),
      "Phone": fullPhoneNumber.trim(),
      "Email": controllers["Email"]!.text.trim().toLowerCase(),
      "Mobile": fullMobileNumber.trim(),
      "VAT_No": controllers["VAT_No"]!.text.trim().toUpperCase(),
      "GSTIN_Registered": gstRegistered ? "Y" : "N",
      "RCM_Applicable": rcmApplicable ? "Y" : "N",
      "Remarks": controllers["Remarks"]!.text.trim().toUpperCase(),
    };
    
    if (gstRegistered && (controllers["GSTIN"]?.text.trim().isNotEmpty ?? false)) {
      payload["GSTIN"] = controllers["GSTIN"]!.text.trim().toUpperCase();
    }

    try {
      final result = await widget.dataService.createClient(payload);
      setState(() => isLoading = false);

      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Client created successfully'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pop(context, {
          'success': true,
          'Client': controllers["Client_Name"]!.text.trim().toUpperCase(),
          'Client_Name': controllers["Client_Name"]!.text.trim().toUpperCase(),
          'Contact': controllers["Contact_Person"]!.text.trim().toUpperCase(),
          'Contact_Person': controllers["Contact_Person"]!.text.trim().toUpperCase(),
          'city': controllers["City"]!.text.trim(),
          'City': controllers["City"]!.text.trim(),
          'Country': selectedCountryName,
          'country': selectedCountryName,
          'CountryCode': finalCountryCode,
          'CountryPhoneCode': finalCountryCode,
          'RefID': result['data']?['RefID'] ?? result['data']?['Ref_id'] ?? 'TEMP-${DateTime.now().millisecondsSinceEpoch}',
          'Mobile': fullMobileNumber.trim(),
          'Phone': fullPhoneNumber.trim(),
          'Email': controllers["Email"]!.text.trim().toLowerCase(),
          'Status': recordStatus, 
          'Record_Status': recordStatus,
          'detected_from_branch': (detectedCountry != null),
          'api_detected_country': detectedCountry,
          'api_detected_phone_code': detectedPhoneCode,
        });
      } else {
        _handleCreateClientError(result);
      }
    } catch (e) {
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: ${e.toString()}'),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _handleCreateClientError(Map<String, dynamic> result) {
    String message = result['message'] ?? 'Failed to create client';
    Color backgroundColor = AppColors.error;

    if (result['type'] == 'duplicate') {
      message = 'This client already exists in the system';
      backgroundColor = AppColors.warning;
      _setFieldError("Client_Name", "This client already exists");
    } else if (result['type'] == 'validation') {
      if (result['errors'] is Map) {
        Map<String, dynamic> errors = result['errors'];
        errors.forEach((field, error) {
          String fieldKey = _mapFieldName(field);
          if (fieldKey.isNotEmpty) {
            _setFieldError(fieldKey, error.toString());
          }
        });
        message = 'Please fix the validation errors below';
      }
    } else if (result['type'] == 'session_error' || result['type'] == 'backend_error') {
      message = result['message'] ?? 'Backend configuration error. Please contact system administrator.';
      backgroundColor = AppColors.error;
      if (result['message']?.contains('logout') == true) {
        _showBackendErrorDialog();
        return;
      }
    } else if (result['type'] == 'auth_error') {
      message = 'Session expired. Please login again.';
      backgroundColor = AppColors.error;
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) Navigator.pushReplacementNamed(context, '/login');
      });
      return;
    } else if (result['type'] == 'timeout') {
      message = 'Request timeout. Please check your connection and try again.';
      backgroundColor = AppColors.warning;
    } else if (result['type'] == 'network') {
      message = 'Network connection error. Please check your internet connection.';
      backgroundColor = AppColors.error;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _showBackendErrorDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: AppColors.error),
            SizedBox(width: 8),
            Text('Backend Error', style: TextStyle(color: AppColors.error)),
          ],
        ),
        content: const Text(
          'Backend configuration error. Please try logging out and logging back in.', 
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16)
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context); 
              await widget.dataService.clearSession();
              if (mounted) Navigator.pushReplacementNamed(context, '/login');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  void _logout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout, color: AppColors.textSecondary),
            SizedBox(width: 8),
            Text('Logout', style: TextStyle(color: AppColors.textPrimary)),
          ],
        ),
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
              await widget.dataService.clearSession();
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

  String _mapFieldName(String serverField) {
    Map<String, String> fieldMapping = {
      'client_name': 'Client_Name',
      'contact_person': 'Contact_Person',
      'email': 'Email',
      'mobile': 'Mobile',
      'phone': 'Phone',
      'area': 'Area',
      'country': 'Country',
      'state': 'State',
      'city': 'City',
      'zip_code': 'Zip_Code',
      'gstin': 'GSTIN',
      'vat_no': 'VAT_No',
    };
    return fieldMapping[serverField.toLowerCase()] ?? '';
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
        color: isError ? AppColors.error : const Color(0xFF757575),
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
          color: isError ? AppColors.error : const Color(0xFF757575), 
          width: isError ? 1.5 : 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? AppColors.error : Colors.blue[900]!, 
          width: 1.5
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.error, width: 2),
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: 12, 
        vertical: isDropdown ? 8 : 10
      ),
      errorText: errorText,
      errorStyle: const TextStyle(color: AppColors.error, fontSize: 11),
      suffixIcon: suffixIcon,
      isDense: true,
    );
  }

  Widget buildField(String key) {
    final Set<String> mandatoryFields = {
      "Client_Name",
      "Contact_Person", 
      "Area", 
      "Country", 
      "Phone", 
      "Email", 
      "Mobile"
    };

    final Set<String> noCapsFields = {"Email", "Zip_Code", "City", "State", "Country"};

    Widget buildLabel(String label, bool isMandatory) {
      return RichText(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: errorFields.contains(key) ? AppColors.error : const Color(0xFF212121), 
            fontSize: 12,
          ),
          children: isMandatory
              ? const [TextSpan(text: ' *', style: TextStyle(color: AppColors.error))]
              : [],
        ),
      );
    }

    bool hasError = errorFields.contains(key);
    String? errorText = fieldErrors[key];

    if (key == "Country") {
      List<String> countryList = availableCountries.keys.toList()..sort();
      
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: countryList.contains(selectedCountryName) ? selectedCountryName : null,
              decoration: _inputDecoration(
                isError: hasError,
                errorText: errorText,
                isDropdown: true,
              ),
              style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
              dropdownColor: Colors.white,
              items: countryList.map((String countryName) {
                final phoneCode = availableCountries[countryName] ?? '91';
                return DropdownMenuItem<String>(
                  value: countryName,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            countryName,
                            style: const TextStyle(fontSize: 14, color: Color(0xFF212121)),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            phoneCode,
                            style: const TextStyle(
                              fontSize: 12, 
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
              onChanged: (String? newCountryName) {
                if (newCountryName != null) {
                  _handleCountrySelection(newCountryName);
                }
              },
              hint: Text(
                isDetectingCountry ? 'Loading...' : 'Select Country',
                style: TextStyle(
                  color: isDetectingCountry ? AppColors.primary : const Color(0xFF757575), 
                  fontSize: 14,
                ),
              ),
              isExpanded: true,
              icon: Icon(
                isDetectingCountry ? Icons.refresh : Icons.arrow_drop_down,
                color: hasError ? AppColors.error : const Color(0xFF757575),
              ),
              menuMaxHeight: 300,
            ),
          ],
        ),
      );
    }

    if (key == "Mobile" || key == "Phone") {
      String phoneCountryIso = _getIsoCodeForIntlField(selectedCountryName ?? 'India');
      
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 6),
            IntlPhoneField(
              key: ValueKey('${key}_${phoneCountryIso}_${selectedCountryCode}_${DateTime.now().millisecondsSinceEpoch}'),
              initialCountryCode: phoneCountryIso,
              decoration: _inputDecoration(
                isError: hasError,
                errorText: hasError ? errorText : null,
              ).copyWith(
                labelText: null, 
              ),
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              dropdownTextStyle: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              onChanged: (phone) {
                if (hasError) {
                  setState(() {
                    errorFields.remove(key);
                    fieldErrors.remove(key);
                  });
                }
                if (key == "Mobile") {
                  fullMobileNumber = phone.completeNumber;
                } else if (key == "Phone") {
                  fullPhoneNumber = phone.completeNumber;
                }
              },
              initialValue: '',
              showDropdownIcon: true,
              flagsButtonPadding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ],
        ),
      );
    }

    // Regular text fields
    TextInputType inputType = TextInputType.text;
    bool isEmail = key.contains("Email");
    bool isNumeric = key == "Zip_Code"; 
    bool isMultiline = key == "Remarks";
    
    if (isEmail) inputType = TextInputType.emailAddress;
    if (isNumeric) inputType = TextInputType.number;
    if (key == "Door_No") inputType = TextInputType.streetAddress;

    List<TextInputFormatter> inputFormatters = [];
    
    if (isEmail) {
      inputFormatters = [
        FilteringTextInputFormatter.deny(RegExp(r'\s')), 
      ];
    } else if (isNumeric) {
      inputFormatters = [
        FilteringTextInputFormatter.digitsOnly,
      ];
    } else if (!noCapsFields.contains(key)) {
      inputFormatters = [
        UpperCaseTextFormatter(),
      ];
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
          const SizedBox(height: 6),
          TextField(
            controller: controllers[key],
            keyboardType: inputType,
            maxLines: isMultiline ? 3 : 1,
            inputFormatters: inputFormatters,
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            decoration: _inputDecoration(
              isError: hasError, 
              errorText: hasError ? errorText : null,
            ).copyWith(
              labelText: null, 
            ),
            onChanged: (value) {
              if (hasError) {
                setState(() {
                  errorFields.remove(key);
                  fieldErrors.remove(key);
                });
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final padding = width * 0.04;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 50),
              child: Column(
                children: [
                  // Header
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
                                  const Icon(Icons.image_not_supported, color: Colors.white, size: 26),
                            ),
                            SizedBox(width: width * 0.02),
                            const Text(
                              'FRESA SALES',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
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
                  
                  // Page Title
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: padding, vertical: 8),
                    child: const Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Client Create',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF212121),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Form Fields
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(horizontal: padding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // All fields
                          ...clientBodyTemplate.keys.map((key) => buildField(key)).toList(),
                          
                          const SizedBox(height: 16),
                          
                          // iOS-STYLE GST TOGGLE SWITCH
                          _buildToggleSwitch(
                            label: 'GST Registered',
                            value: gstRegistered,
                            onChanged: (val) {
                              setState(() {
                                gstRegistered = val;
                                if (!val) {
                                  controllers["GSTIN"]?.clear();
                                  errorFields.remove("GSTIN");
                                  fieldErrors.remove("GSTIN");
                                }
                              });
                            },
                          ),
                          
                          // GSTIN Field (Conditional)
                          if (gstRegistered) ...[
                            const SizedBox(height: 12),
                            RichText(
                              text: const TextSpan(
                                text: "GSTIN",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF212121),
                                  fontSize: 12,
                                ),
                                children: [
                                  TextSpan(text: ' *', style: TextStyle(color: AppColors.error))
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: controllers["GSTIN"] ??= TextEditingController(),
                              inputFormatters: [UpperCaseTextFormatter()],
                              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                              decoration: _inputDecoration(
                                isError: errorFields.contains("GSTIN"),
                                errorText: fieldErrors["GSTIN"],
                              ).copyWith(
                                labelText: null,
                              ),
                              onChanged: (value) {
                                if (errorFields.contains("GSTIN")) {
                                  setState(() {
                                    errorFields.remove("GSTIN");
                                    fieldErrors.remove("GSTIN");
                                  });
                                }
                              },
                            ),
                          ],
                          
                          const SizedBox(height: 16),
                          
                          // iOS-STYLE RCM TOGGLE SWITCH
                          _buildToggleSwitch(
                            label: 'RCM Applicable',
                            value: rcmApplicable,
                            onChanged: (val) => setState(() => rcmApplicable = val),
                          ),
                          
                          const SizedBox(height: 20),
                          
                          // Submit Button - removed "+" icon
                          Center(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF4CAF50),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                elevation: 4,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: isLoading ? null : _createClient,
                              child: isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2, 
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Save'),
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
          
          // Footer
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

      