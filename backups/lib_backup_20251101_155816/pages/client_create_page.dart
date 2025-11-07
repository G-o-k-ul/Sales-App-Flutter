import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import '../services/data_service.dart';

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

// Custom formatter to convert text to uppercase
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

// Country Search Dialog Widget
class CountrySearchDialog extends StatefulWidget {
  final Map<String, String> countries;
  final String? selectedCountry;
  final Function(String) onCountrySelected;

  const CountrySearchDialog({
    Key? key,
    required this.countries,
    this.selectedCountry,
    required this.onCountrySelected,
  }) : super(key: key);

  @override
  State<CountrySearchDialog> createState() => _CountrySearchDialogState();
}

class _CountrySearchDialogState extends State<CountrySearchDialog> {
  final TextEditingController searchController = TextEditingController();
  List<MapEntry<String, String>> filteredCountries = [];

  @override
  void initState() {
    super.initState();
    filteredCountries = widget.countries.entries.toList();
    filteredCountries.sort((a, b) => a.value.compareTo(b.value));
  }

  void _filterCountries(String query) {
    setState(() {
      if (query.isEmpty) {
        filteredCountries = widget.countries.entries.toList();
      } else {
        filteredCountries = widget.countries.entries
            .where((entry) =>
                entry.key.toLowerCase().contains(query.toLowerCase()) ||
                entry.value.toLowerCase().contains(query.toLowerCase()))
            .toList();
      }
      filteredCountries.sort((a, b) => a.value.compareTo(b.value));
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Select Country',
                  style: TextStyle(
                    fontSize: 18, 
                    fontWeight: FontWeight.bold, 
                    color: AppColors.textPrimary
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: AppColors.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: searchController,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search countries...',
                hintStyle: const TextStyle(color: AppColors.textSecondary),
                prefixIcon: const Icon(Icons.search, color: AppColors.primary),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppColors.primary, width: 2),
                ),
              ),
              onChanged: _filterCountries,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: filteredCountries.length,
                itemBuilder: (context, index) {
                  final entry = filteredCountries[index];
                  final isSelected = entry.value == widget.selectedCountry;
                  
                  return ListTile(
                    title: Text(
                      '${entry.key} - ${entry.value}', 
                      style: const TextStyle(color: AppColors.textPrimary)
                    ),
                    trailing: isSelected ? const Icon(Icons.check, color: AppColors.success) : null,
                    tileColor: isSelected ? AppColors.surface : null,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    onTap: () {
                      widget.onCountrySelected(entry.value);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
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
  final Map<String, String> fieldErrors = {}; // For specific field errors
  String fullMobileNumber = "";
  String fullPhoneNumber = "";
  String recordStatus = "PENDING"; // Default to PENDING and not changeable by user
  bool isLoading = false;
  bool gstRegistered = false;
  bool rcmApplicable = false;
  String? selectedCountry = "INDIA"; // Default to India
  String selectedCountryCode = "IN"; // Default country code

  // Complete ISO 3166 country list with country codes
  final Map<String, String> countries = {
    'AD': 'ANDORRA',
    'AE': 'UNITED ARAB EMIRATES',
    'AF': 'AFGHANISTAN',
    'AG': 'ANTIGUA AND BARBUDA',
    'AI': 'ANGUILLA',
    'AL': 'ALBANIA',
    'AM': 'ARMENIA',
    'AO': 'ANGOLA',
    'AQ': 'ANTARCTICA',
    'AR': 'ARGENTINA',
    'AS': 'AMERICAN SAMOA',
    'AT': 'AUSTRIA',
    'AU': 'AUSTRALIA',
    'AW': 'ARUBA',
    'AX': 'ÅLAND ISLANDS',
    'AZ': 'AZERBAIJAN',
    'BA': 'BOSNIA AND HERZEGOVINA',
    'BB': 'BARBADOS',
    'BD': 'BANGLADESH',
    'BE': 'BELGIUM',
    'BF': 'BURKINA FASO',
    'BG': 'BULGARIA',
    'BH': 'BAHRAIN',
    'BI': 'BURUNDI',
    'BJ': 'BENIN',
    'BL': 'SAINT BARTHÉLEMY',
    'BM': 'BERMUDA',
    'BN': 'BRUNEI DARUSSALAM',
    'BO': 'BOLIVIA',
    'BQ': 'BONAIRE, SINT EUSTATIUS AND SABA',
    'BR': 'BRAZIL',
    'BS': 'BAHAMAS',
    'BT': 'BHUTAN',
    'BV': 'BOUVET ISLAND',
    'BW': 'BOTSWANA',
    'BY': 'BELARUS',
    'BZ': 'BELIZE',
    'CA': 'CANADA',
    'CC': 'COCOS (KEELING) ISLANDS',
    'CD': 'CONGO, DEMOCRATIC REPUBLIC OF THE',
    'CF': 'CENTRAL AFRICAN REPUBLIC',
    'CG': 'CONGO',
    'CH': 'SWITZERLAND',
    'CI': 'CÔTE D\'IVOIRE',
    'CK': 'COOK ISLANDS',
    'CL': 'CHILE',
    'CM': 'CAMEROON',
    'CN': 'CHINA',
    'CO': 'COLOMBIA',
    'CR': 'COSTA RICA',
    'CU': 'CUBA',
    'CV': 'CAPE VERDE',
    'CW': 'CURAÇAO',
    'CX': 'CHRISTMAS ISLAND',
    'CY': 'CYPRUS',
    'CZ': 'CZECHIA',
    'DE': 'GERMANY',
    'DJ': 'DJIBOUTI',
    'DK': 'DENMARK',
    'DM': 'DOMINICA',
    'DO': 'DOMINICAN REPUBLIC',
    'DZ': 'ALGERIA',
    'EC': 'ECUADOR',
    'EE': 'ESTONIA',
    'EG': 'EGYPT',
    'EH': 'WESTERN SAHARA',
    'ER': 'ERITREA',
    'ES': 'SPAIN',
    'ET': 'ETHIOPIA',
    'FI': 'FINLAND',
    'FJ': 'FIJI',
    'FK': 'FALKLAND ISLANDS (MALVINAS)',
    'FM': 'MICRONESIA, FEDERATED STATES OF',
    'FO': 'FAROE ISLANDS',
    'FR': 'FRANCE',
    'GA': 'GABON',
    'GB': 'UNITED KINGDOM',
    'GD': 'GRENADA',
    'GE': 'GEORGIA',
    'GF': 'FRENCH GUIANA',
    'GG': 'GUERNSEY',
    'GH': 'GHANA',
    'GI': 'GIBRALTAR',
    'GL': 'GREENLAND',
    'GM': 'GAMBIA',
    'GN': 'GUINEA',
    'GP': 'GUADELOUPE',
    'GQ': 'EQUATORIAL GUINEA',
    'GR': 'GREECE',
    'GS': 'SOUTH GEORGIA AND THE SOUTH SANDWICH ISLANDS',
    'GT': 'GUATEMALA',
    'GU': 'GUAM',
    'GW': 'GUINEA-BISSAU',
    'GY': 'GUYANA',
    'HK': 'HONG KONG',
    'HM': 'HEARD ISLAND AND MCDONALD ISLANDS',
    'HN': 'HONDURAS',
    'HR': 'CROATIA',
    'HT': 'HAITI',
    'HU': 'HUNGARY',
    'ID': 'INDONESIA',
    'IE': 'IRELAND',
    'IL': 'ISRAEL',
    'IM': 'ISLE OF MAN',
    'IN': 'INDIA',
    'IO': 'BRITISH INDIAN OCEAN TERRITORY',
    'IQ': 'IRAQ',
    'IR': 'IRAN, ISLAMIC REPUBLIC OF',
    'IS': 'ICELAND',
    'IT': 'ITALY',
    'JE': 'JERSEY',
    'JM': 'JAMAICA',
    'JO': 'JORDAN',
    'JP': 'JAPAN',
    'KE': 'KENYA',
    'KG': 'KYRGYZSTAN',
    'KH': 'CAMBODIA',
    'KI': 'KIRIBATI',
    'KM': 'COMOROS',
    'KN': 'SAINT KITTS AND NEVIS',
    'KP': 'KOREA, DEMOCRATIC PEOPLE\'S REPUBLIC OF',
    'KR': 'KOREA, REPUBLIC OF',
    'KW': 'KUWAIT',
    'KY': 'CAYMAN ISLANDS',
    'KZ': 'KAZAKHSTAN',
    'LA': 'LAO PEOPLE\'S DEMOCRATIC REPUBLIC',
    'LB': 'LEBANON',
    'LC': 'SAINT LUCIA',
    'LI': 'LIECHTENSTEIN',
    'LK': 'SRI LANKA',
    'LR': 'LIBERIA',
    'LS': 'LESOTHO',
    'LT': 'LITHUANIA',
    'LU': 'LUXEMBOURG',
    'LV': 'LATVIA',
    'LY': 'LIBYA',
    'MA': 'MOROCCO',
    'MC': 'MONACO',
    'MD': 'MOLDOVA, REPUBLIC OF',
    'ME': 'MONTENEGRO',
    'MF': 'SAINT MARTIN (FRENCH PART)',
    'MG': 'MADAGASCAR',
    'MH': 'MARSHALL ISLANDS',
    'MK': 'NORTH MACEDONIA',
    'ML': 'MALI',
    'MM': 'MYANMAR',
    'MN': 'MONGOLIA',
    'MO': 'MACAO',
    'MP': 'NORTHERN MARIANA ISLANDS',
    'MQ': 'MARTINIQUE',
    'MR': 'MAURITANIA',
    'MS': 'MONTSERRAT',
    'MT': 'MALTA',
    'MU': 'MAURITIUS',
    'MV': 'MALDIVES',
    'MW': 'MALAWI',
    'MX': 'MEXICO',
    'MY': 'MALAYSIA',
    'MZ': 'MOZAMBIQUE',
    'NA': 'NAMIBIA',
    'NC': 'NEW CALEDONIA',
    'NE': 'NIGER',
    'NF': 'NORFOLK ISLAND',
    'NG': 'NIGERIA',
    'NI': 'NICARAGUA',
    'NL': 'NETHERLANDS',
    'NO': 'NORWAY',
    'NP': 'NEPAL',
    'NR': 'NAURU',
    'NU': 'NIUE',
    'NZ': 'NEW ZEALAND',
    'OM': 'OMAN',
    'PA': 'PANAMA',
    'PE': 'PERU',
    'PF': 'FRENCH POLYNESIA',
    'PG': 'PAPUA NEW GUINEA',
    'PH': 'PHILIPPINES',
    'PK': 'PAKISTAN',
    'PL': 'POLAND',
    'PM': 'SAINT PIERRE AND MIQUELON',
    'PN': 'PITCAIRN',
    'PR': 'PUERTO RICO',
    'PS': 'PALESTINE, STATE OF',
    'PT': 'PORTUGAL',
    'PW': 'PALAU',
    'PY': 'PARAGUAY',
    'QA': 'QATAR',
    'RE': 'RÉUNION',
    'RO': 'ROMANIA',
    'RS': 'SERBIA',
    'RU': 'RUSSIAN FEDERATION',
    'RW': 'RWANDA',
    'SA': 'SAUDI ARABIA',
    'SB': 'SOLOMON ISLANDS',
    'SC': 'SEYCHELLES',
    'SD': 'SUDAN',
    'SE': 'SWEDEN',
    'SG': 'SINGAPORE',
    'SH': 'SAINT HELENA, ASCENSION AND TRISTAN DA CUNHA',
    'SI': 'SLOVENIA',
    'SJ': 'SVALBARD AND JAN MAYEN',
    'SK': 'SLOVAKIA',
    'SL': 'SIERRA LEONE',
    'SM': 'SAN MARINO',
    'SN': 'SENEGAL',
    'SO': 'SOMALIA',
    'SR': 'SURINAME',
    'SS': 'SOUTH SUDAN',
    'ST': 'SAO TOME AND PRINCIPE',
    'SV': 'EL SALVADOR',
    'SX': 'SINT MAARTEN (DUTCH PART)',
    'SY': 'SYRIAN ARAB REPUBLIC',
    'SZ': 'ESWATINI',
    'TC': 'TURKS AND CAICOS ISLANDS',
    'TD': 'CHAD',
    'TF': 'FRENCH SOUTHERN TERRITORIES',
    'TG': 'TOGO',
    'TH': 'THAILAND',
    'TJ': 'TAJIKISTAN',
    'TK': 'TOKELAU',
    'TL': 'TIMOR-LESTE',
    'TM': 'TURKMENISTAN',
    'TN': 'TUNISIA',
    'TO': 'TONGA',
    'TR': 'TURKEY',
    'TT': 'TRINIDAD AND TOBAGO',
    'TV': 'TUVALU',
    'TW': 'TAIWAN, PROVINCE OF CHINA',
    'TZ': 'TANZANIA, UNITED REPUBLIC OF',
    'UA': 'UKRAINE',
    'UG': 'UGANDA',
    'UM': 'UNITED STATES MINOR OUTLYING ISLANDS',
    'US': 'UNITED STATES',
    'UY': 'URUGUAY',
    'UZ': 'UZBEKISTAN',
    'VA': 'HOLY SEE (VATICAN CITY STATE)',
    'VC': 'SAINT VINCENT AND THE GRENADINES',
    'VE': 'VENEZUELA, BOLIVARIAN REPUBLIC OF',
    'VG': 'VIRGIN ISLANDS, BRITISH',
    'VI': 'VIRGIN ISLANDS, U.S.',
    'VN': 'VIET NAM',
    'VU': 'VANUATU',
    'WF': 'WALLIS AND FUTUNA',
    'WS': 'SAMOA',
    'YE': 'YEMEN',
    'YT': 'MAYOTTE',
    'ZA': 'SOUTH AFRICA',
    'ZM': 'ZAMBIA',
    'ZW': 'ZIMBABWE',
  };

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
    "Port": "",
    "VAT_No": "",
    "State_Code": "",
    "Remarks": ""
  };

  // Map for field labels with proper text formatting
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
    'Port': 'Port',
    'VAT_No': 'VAT No',
    'State_Code': 'State Code',
    'Remarks': 'Remarks',
    'GSTIN': 'GSTIN',
  };

  // Global keys for phone fields to reset them when country changes
  final GlobalKey<FormFieldState> mobileFieldKey = GlobalKey<FormFieldState>();
  final GlobalKey<FormFieldState> phoneFieldKey = GlobalKey<FormFieldState>();

  @override
  void initState() {
    super.initState();
    for (var key in clientBodyTemplate.keys) {
      controllers[key] = TextEditingController();
    }
    
    // Set default country
    controllers["Country"]!.text = selectedCountry ?? "";
    
    // Set initial country code based on selected country
    selectedCountryCode = _getCountryCodeFromCountryName(selectedCountry ?? "INDIA");
    
    // Debug print
    debugPrint('Initial selected country: $selectedCountry');
    debugPrint('Initial country code: $selectedCountryCode');
    debugPrint('Default record status: $recordStatus');
    debugPrint('Sales Person ID available: ${widget.dataService.empSalespersonId}');
  }

  @override
  void dispose() {
    for (var c in controllers.values) c.dispose();
    super.dispose();
  }

  // Helper method to get country code from country name
  String _getCountryCodeFromCountryName(String countryName) {
    for (var entry in countries.entries) {
      if (entry.value == countryName) {
        return entry.key;
      }
    }
    return 'IN'; // Default to India if not found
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

  // Show searchable country dialog
  void _showCountrySearchDialog() {
    showDialog(
      context: context,
      builder: (context) => CountrySearchDialog(
        countries: countries,
        selectedCountry: selectedCountry,
        onCountrySelected: (country) {
          debugPrint('Country selected from dialog: $country');
          setState(() {
            selectedCountry = country;
            controllers["Country"]!.text = country;
            
            // Update country code for phone fields
            selectedCountryCode = _getCountryCodeFromCountryName(country);
            debugPrint('Updated country code to: $selectedCountryCode');
            
            // Reset phone numbers when country changes
            fullMobileNumber = "";
            fullPhoneNumber = "";
            
            if (errorFields.contains("Country")) {
              errorFields.remove("Country");
              fieldErrors.remove("Country");
            }
          });
        },
      ),
    );
  }

  // Check for duplicate client before API call
  Future<bool> _isDuplicateClient(String clientName) async {
    try {
      final clients = await widget.dataService.getClients();
      return clients.any((client) => 
        (client['Client'] ?? '').toString().toLowerCase() == clientName.toLowerCase());
    } catch (e) {
      debugPrint('Error checking duplicate: $e');
      return false;
    }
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

    // Check mandatory fields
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
        if (selectedCountry == null || selectedCountry!.trim().isEmpty) {
          _setFieldError(entry.value, "Country is required");
          hasValidationErrors = true;
        }
      } else if (controllers[entry.value]?.text.trim().isEmpty ?? true) {
        _setFieldError(entry.value, "${entry.key} is required");
        hasValidationErrors = true;
      }
    }

    // Validate email format
    if (controllers["Email"]?.text.trim().isNotEmpty ?? false) {
      String email = controllers["Email"]!.text.trim();
      bool emailValid = RegExp(r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(email);
      if (!emailValid) {
        _setFieldError("Email", "Please enter a valid email address");
        hasValidationErrors = true;
      }
    }

    if (hasValidationErrors) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill the mandatory fields'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // Validate that we have a sales person ID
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

    // Check for duplicate client locally first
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

    // Debug: Log selected country before creating payload
    debugPrint('Selected country before payload: $selectedCountry');
    debugPrint('Country controller text: ${controllers["Country"]!.text}');

    // Create payload - ENSURE country is not null or empty
    final String countryValue = selectedCountry?.trim() ?? "INDIA";
    if (countryValue.isEmpty) {
      debugPrint('WARNING: Country value is empty, setting to INDIA');
    }

    // Parse sales person ID - TEMPORARY FIX for backend issue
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

    final payload = {
      "Client_Name": controllers["Client_Name"]!.text.trim().toUpperCase(),
      "Record_Status": recordStatus, // Always PENDING - not user selectable
      "Sales_Person_id": salesPersonId, // TEMPORARY FIX: Include in payload directly
      "Contact_Person": controllers["Contact_Person"]!.text.trim().toUpperCase(),
      "Door_No": controllers["Door_No"]!.text.trim().toUpperCase(),
      "Building_Name": controllers["Building_Name"]!.text.trim().toUpperCase(),
      "Street": controllers["Street"]!.text.trim().toUpperCase(),
      "Area": controllers["Area"]!.text.trim().toUpperCase(),
      "City": controllers["City"]!.text.trim(),
      "State": controllers["State"]!.text.trim(),
      "Country": countryValue,
      "Zip_Code": controllers["Zip_Code"]!.text.trim(),
      "Phone": fullPhoneNumber.trim(),
      "Email": controllers["Email"]!.text.trim().toLowerCase(),
      "Mobile": fullMobileNumber.trim(),
      "Port": controllers["Port"]!.text.trim().toUpperCase(),
      "VAT_No": controllers["VAT_No"]!.text.trim().toUpperCase(),
      "State_Code": controllers["State_Code"]!.text.trim().toUpperCase(),
      "GSTIN_Registered": gstRegistered ? "Y" : "N",
      "RCM_Applicable": rcmApplicable ? "Y" : "N",
      "Remarks": controllers["Remarks"]!.text.trim().toUpperCase(),
    };

    if (gstRegistered && (controllers["GSTIN"]?.text.trim().isNotEmpty ?? false)) {
      payload["GSTIN"] = controllers["GSTIN"]!.text.trim().toUpperCase();
    }

    // Debug: Log the complete payload
    debugPrint('=== CLIENT CREATE PAYLOAD ===');
    debugPrint('Record_Status: ${payload["Record_Status"]} (Auto-set to PENDING)');
    debugPrint('Sales_Person_id: ${payload["Sales_Person_id"]} (TEMPORARY FIX: Included in payload)');
    debugPrint('Available session data: empSalespersonId=${widget.dataService.empSalespersonId}');
    debugPrint('Country field: ${payload["Country"]}');
    debugPrint('City field: ${payload["City"]}');
    debugPrint('Full payload: $payload');
    debugPrint('NOTE: This is a temporary fix. Backend should read from headers instead.');
    debugPrint('=============================');

    // Remove empty values but KEEP important fields
    payload.removeWhere((key, value) => 
      value == null || 
      (value is String && value.trim().isEmpty && key != "Country" && key != "Record_Status") ||
      (value is int && value == 0 && key != "Sales_Person_id") // Don't remove Sales_Person_id even if 0
    );

    // Final check to ensure required fields are in payload
    if (!payload.containsKey("Country") || payload["Country"] == null) {
      payload["Country"] = "INDIA"; // Fallback
      debugPrint('FALLBACK: Added Country to payload');
    }
    if (!payload.containsKey("Record_Status") || payload["Record_Status"] == null) {
      payload["Record_Status"] = "PENDING"; // Ensure PENDING status
      debugPrint('FALLBACK: Added Record_Status to payload');
    }
    if (!payload.containsKey("Sales_Person_id") || payload["Sales_Person_id"] == null) {
      payload["Sales_Person_id"] = salesPersonId; // Ensure Sales_Person_id is present
      debugPrint('FALLBACK: Added Sales_Person_id to payload');
    }

    try {
      debugPrint('Sending payload to API with Sales_Person_id included (temporary fix)...');
      final result = await widget.dataService.createClient(payload);
      setState(() => isLoading = false);

      debugPrint('=== API RESPONSE ===');
      debugPrint('Create client result: $result');
      debugPrint('==================');

      if (result['success'] == true) {
        // Success case
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Client created successfully with PENDING status'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
        
        // Return data to previous page
        Navigator.pop(context, {
          'success': true,
          'Client': controllers["Client_Name"]!.text.trim().toUpperCase(),
          'Contact': controllers["Contact_Person"]!.text.trim().toUpperCase(),
          'city': controllers["City"]!.text.trim(),
          'City': controllers["City"]!.text.trim(),
          'Country': countryValue,
          'country': countryValue,
          'RefID': 'TEMP-${DateTime.now().millisecondsSinceEpoch}',
          'Mobile': fullMobileNumber.trim(),
          'Status': recordStatus,
        });
      } else {
        // Error case
        String message = result['message'] ?? 'Failed to create client';
        Color backgroundColor = AppColors.error;

        if (result['type'] == 'duplicate') {
          message = 'This client already exists in the system';
          backgroundColor = AppColors.warning;
          _setFieldError("Client_Name", "This client already exists");
        } else if (result['type'] == 'validation') {
          // Handle field-specific validation errors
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
          // For backend errors, suggest logout/login
          if (result['message']?.contains('logout') == true) {
            // Show logout option
            _showBackendErrorDialog();
            return;
          }
        } else if (result['type'] == 'auth_error') {
          message = 'Session expired. Please login again.';
          backgroundColor = AppColors.error;
          Navigator.pushReplacementNamed(context, '/login');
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
    } catch (e) {
      setState(() => isLoading = false);
      
      debugPrint('Exception during client creation: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: ${e.toString()}'),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // Show dialog for backend errors that might require logout/login
  void _showBackendErrorDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
              Navigator.pop(context); // Close dialog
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

  // Logout function similar to outstandings list page
  void _logout(BuildContext context) {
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

  // Map server field names to local field names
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
      'state_code': 'State_Code',
    };
    return fieldMapping[serverField.toLowerCase()] ?? '';
  }

  // Updated InputDecoration with curved edges like call entry
  InputDecoration _inputDecoration({
    required bool isError,
    String? label,
    String? errorText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        color: isError ? AppColors.error : AppColors.textSecondary,
        fontSize: 12
      ),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppColors.textSecondary),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? AppColors.error : AppColors.textSecondary,
          width: isError ? 1.5 : 1
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isError ? AppColors.error : AppColors.primary,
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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

    // Fields that should NOT be capitalized - preserve proper case
    final Set<String> noCapsFields = {"Email", "Zip_Code", "City", "State", "Country"};

    Widget buildLabel(String label, bool isMandatory) {
      return RichText(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: errorFields.contains(key) ? AppColors.error : AppColors.textPrimary,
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

    // Country field with search functionality
    if (key == "Country") {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 3),
            GestureDetector(
              onTap: _showCountrySearchDialog,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: hasError ? AppColors.error : AppColors.textSecondary,
                    width: hasError ? 1.5 : 1,
                  ),
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          selectedCountry ?? 'Select Country',
                          style: TextStyle(
                            fontSize: 14,
                            color: selectedCountry != null ? AppColors.textPrimary : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search, color: AppColors.textSecondary, size: 20),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_drop_down, color: AppColors.textSecondary, size: 20),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (hasError && errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 5, left: 8),
                child: Text(
                  errorText,
                  style: const TextStyle(color: AppColors.error, fontSize: 11),
                ),
              ),
          ],
        ),
      );
    }

    // Phone fields with dynamic country code
    if (key == "Mobile" || key == "Phone") {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
            const SizedBox(height: 3),
            IntlPhoneField(
              key: key == "Mobile" ? ValueKey("mobile_$selectedCountryCode") : ValueKey("phone_$selectedCountryCode"),
              initialCountryCode: selectedCountryCode,
              decoration: _inputDecoration(
                isError: hasError,
                errorText: errorText,
              ),
              onChanged: (phone) {
                if (hasError) {
                  setState(() {
                    errorFields.remove(key);
                    fieldErrors.remove(key);
                  });
                }
                if (key == "Mobile") {
                  fullMobileNumber = phone.completeNumber;
                  debugPrint('Mobile number: $fullMobileNumber');
                }
                if (key == "Phone") {
                  fullPhoneNumber = phone.completeNumber;
                  debugPrint('Phone number: $fullPhoneNumber');
                }
              },
            ),
          ],
        ),
      );
    }

    TextInputType inputType = TextInputType.text;
    bool isEmail = key.contains("Email");
    bool isNumeric = key == "Zip_Code"; // Only Zip_Code should be numeric-only
    
    if (isEmail) inputType = TextInputType.emailAddress;
    if (isNumeric) inputType = TextInputType.number;
    if (key == "Door_No") inputType = TextInputType.streetAddress; // Better keyboard for door numbers

    // Set input formatters based on field type
    List<TextInputFormatter> inputFormatters = [];
    
    if (isEmail) {
      // Email should remain lowercase
      inputFormatters = [
        FilteringTextInputFormatter.deny(RegExp(r'\s')), // No spaces in email
      ];
    } else if (key == "Door_No") {
      // Door number: allow all characters including symbols, letters, and numbers
      inputFormatters = [
        UpperCaseTextFormatter(), // Just convert to uppercase, no filtering
      ];
    } else if (isNumeric) {
      // Numeric fields - only allow numbers
      inputFormatters = [
        FilteringTextInputFormatter.digitsOnly,
      ];
    } else if (!noCapsFields.contains(key)) {
      // Text fields that should be uppercase (excludes City, State, Country for proper case)
      inputFormatters = [
        UpperCaseTextFormatter(),
      ];
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildLabel(fieldLabels[key]!, mandatoryFields.contains(key)),
          const SizedBox(height: 3),
          TextField(
            controller: controllers[key],
            keyboardType: inputType,
            maxLines: 1,
            inputFormatters: inputFormatters,
            style: const TextStyle(color: AppColors.textPrimary),
            decoration: _inputDecoration(
              isError: hasError, 
              errorText: errorText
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
    final height = MediaQuery.of(context).size.height;
    final padding = width * 0.04;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              color: AppColors.primaryDark,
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
                          fontSize: 18,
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
            // Title section
            Padding(
              padding: EdgeInsets.symmetric(horizontal: padding, vertical: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: const Text(
                  'Client Create',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            // Form content
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    buildField("Client_Name"),
                    // Build all other fields from clientBodyTemplate
                    ...clientBodyTemplate.keys
                        .where((key) => key != "Client_Name")
                        .map((key) => buildField(key))
                        .toList(),
                    const SizedBox(height: 12),
                    // GST Registered Switch
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'GST Registered',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Switch(
                            value: gstRegistered,
                            onChanged: (val) => setState(() => gstRegistered = val),
                            activeColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    // GSTIN field - only show if GST is registered
                    if (gstRegistered)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: const TextSpan(
                                text: "GSTIN",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                  fontSize: 12,
                                ),
                                children: [
                                  TextSpan(text: ' *', style: TextStyle(color: AppColors.error))
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            TextField(
                              controller: controllers["GSTIN"] ??= TextEditingController(),
                              inputFormatters: [UpperCaseTextFormatter()],
                              style: const TextStyle(color: AppColors.textPrimary),
                              decoration: _inputDecoration(
                                isError: errorFields.contains("GSTIN"),
                                errorText: fieldErrors["GSTIN"],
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
                        ),
                      ),
                    const SizedBox(height: 12),
                    // RCM Applicable Switch
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'RCM Applicable',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Switch(
                            value: rcmApplicable,
                            onChanged: (val) => setState(() => rcmApplicable = val),
                            activeColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Submit Button
                    Center(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.textPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: AppColors.cardBorder, width: 1.5),
                          ),
                        ),
                        onPressed: isLoading ? null : _createClient,
                        child: isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2, 
                                  color: AppColors.textPrimary,
                                ),
                              )
                            : const Text('Add Client'),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            // Footer
            Container(
              color: Colors.white,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.copyright_rounded, color: Colors.grey[600], size: 14),
                  const SizedBox(width: 8),
                  Text(
                    'Powered by Fresa Technologies',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: width * 0.025, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
