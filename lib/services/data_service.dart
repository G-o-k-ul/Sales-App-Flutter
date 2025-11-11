import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'dart:async';

class DataService extends ChangeNotifier {
  final storage = const FlutterSecureStorage();
  final String? apiKey = dotenv.env['API_KEY'];

  String? userId;
  String? userName;
  String? employeeRefId;
  String? companyRef;
  String? companyName;
  String? branchName;
  String? salesPersonName;
  String? lastUsername;
  String? lastPassword;

  String? companyRefId;
  
  // *** ADDED: Country/Branch properties ***
  String? branchCountry;
  String? userCountry; 
  String? empCountry;
  String? branchCity;
  String? branchState;
  
  // *** UPDATED: Instance variables for country detection cache ***
  Map<String, String> _branchCountryCache = {};
  String? _detectedCountryForCurrentBranch;
  bool _isDetectingCountry = false;
  
  // *** UPDATED: Instance variables for phone code detection and mapping ***
  Map<String, String> _countryToPhoneCodeCache = {};
  String? _detectedPhoneCodeForCurrentBranch;
  
  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  Map<String, List<Map<String, dynamic>>> _callDataCache = {};
  DateTime? _lastCallDataFetch;
  
  // *** ADDED: Client LOV Cache ***
  List<Map<String, dynamic>>? _clientLovCache;
  DateTime? _lastClientLovFetch;

  // *** NEW: Followup data cache ***
  List<Map<String, dynamic>>? _followupDataCache;
  DateTime? _lastFollowupDataFetch;

  String get empSalespersonId => employeeRefId ?? '';
  String get userFullName => salesPersonName ?? '';
  bool get isLoggedIn => hasValidSession;
  String get lastUsedUsername => lastUsername ?? '';
  String get lastUsedPassword => lastPassword ?? '';

  // *** NEW: Smart country detection getters ***
  String? get detectedBranchCountry => _detectedCountryForCurrentBranch;
  String? get detectedBranchPhoneCode => _detectedPhoneCodeForCurrentBranch;
  bool get isDetectingCountry => _isDetectingCountry;

  // *** NEW: Public getters for extensions ***
  Map<String, String> get branchCountryCache => Map.from(_branchCountryCache);
  Map<String, String> get countryToPhoneCodeCache => Map.from(_countryToPhoneCodeCache);
  int get branchCountryCacheSize => _branchCountryCache.length;
  int get phoneCodeCacheSize => _countryToPhoneCodeCache.length;

  bool get hasValidSession {
    return userId != null && 
           employeeRefId != null && 
           companyRef != null &&
           userId!.trim().isNotEmpty &&
           employeeRefId!.trim().isNotEmpty &&
           companyRef!.trim().isNotEmpty;
  }

  /// *** UPDATED: 100% API-based country detection - NO HARDCODING ***
  static Future<String?> _tryGeocoding(String cityName) async {
    try {
      final encodedCity = Uri.encodeComponent(cityName);
      final url = 'https://nominatim.openstreetmap.org/search?q=$encodedCity&format=json&limit=3&addressdetails=1';
      
      debugPrint('🔍 Trying Nominatim geocoding for: $cityName');
      
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Accept': 'application/json',
          'User-Agent': 'FresaSalesApp/1.0',
        },
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        debugPrint('📍 Nominatim returned ${data.length} results for $cityName');
        
        if (data.isNotEmpty) {
          // Try to find the best match (prefer cities over other place types)
          for (var result in data) {
            if (result['address'] != null) {
              final address = result['address'];
              final country = address['country']?.toString();
              final placeType = result['type']?.toString();
              final category = result['class']?.toString();
              
              debugPrint('  Result: $country (type: $placeType, class: $category)');
              
              if (country != null && country.isNotEmpty) {
                debugPrint('✅ Nominatim geocoding found: $country for $cityName');
                return country;
              }
            }
          }
        }
      } else {
        debugPrint('❌ Nominatim API error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ Nominatim geocoding error: $e');
    }
    return null;
  }

  /// *** UPDATED: Try REST Countries capital search ***
  static Future<String?> _tryRestCountriesCapitalSearch(String cityName) async {
    try {
      final url = 'https://restcountries.com/v3.1/capital/$cityName';
      
      debugPrint('🌍 Trying REST Countries capital search for: $cityName');
      
      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 8));
      
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        if (data.isNotEmpty) {
          final countryName = data[0]['name']['common']?.toString();
          if (countryName != null) {
            debugPrint('✅ REST Countries capital search found: $countryName for $cityName');
            return countryName;
          }
        }
      } else {
        debugPrint('❌ REST Countries capital search: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ REST Countries capital search error: $e');
    }
    return null;
  }

  /// *** NEW: Try alternative geocoding services ***
  static Future<String?> _tryAlternativeGeocoding(String cityName) async {
    try {
      // Try OpenCage Geocoding (if you have API key)
      final openCageKey = dotenv.env['OPENCAGE_API_KEY'];
      if (openCageKey != null) {
        debugPrint('🔍 Trying OpenCage geocoding for: $cityName');
        
        final encodedCity = Uri.encodeComponent(cityName);
        final url = 'https://api.opencagedata.com/geocode/v1/json?q=$encodedCity&key=$openCageKey&limit=1';
        
        final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
        
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['results'] != null && (data['results'] as List).isNotEmpty) {
            final country = data['results'][0]['components']?['country']?.toString();
            if (country != null) {
              debugPrint('✅ OpenCage geocoding found: $country for $cityName');
              return country;
            }
          }
        }
      }
      
      // Try Mapbox Geocoding (if you have API key)
      final mapboxToken = dotenv.env['MAPBOX_ACCESS_TOKEN'];
      if (mapboxToken != null) {
        debugPrint('🗺️  Trying Mapbox geocoding for: $cityName');
        
        final encodedCity = Uri.encodeComponent(cityName);
        final url = 'https://api.mapbox.com/geocoding/v5/mapbox.places/$encodedCity.json?access_token=$mapboxToken&limit=1';
        
        final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
        
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['features'] != null && (data['features'] as List).isNotEmpty) {
            final context = data['features'][0]['context'] as List?;
            if (context != null) {
              for (var item in context) {
                if (item['id']?.toString().startsWith('country.') == true) {
                  final country = item['text']?.toString();
                  if (country != null) {
                    debugPrint('✅ Mapbox geocoding found: $country for $cityName');
                    return country;
                  }
                }
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Alternative geocoding error: $e');
    }
    return null;
  }

  /// *** NEW: Get phone code from country using REST Countries API ***
  static Future<String?> _getPhoneCodeFromCountry(String countryName) async {
    try {
      final encodedCountry = Uri.encodeComponent(countryName);
      final url = 'https://restcountries.com/v3.1/name/$encodedCountry?fields=idd';
      
      debugPrint('📞 Getting phone code for country: $countryName');
      
      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        
        if (data.isNotEmpty) {
          final country = data[0];
          final idd = country['idd'];
          
          if (idd != null) {
            final root = idd['root']?.toString() ?? '';
            final suffixes = idd['suffixes'] as List<dynamic>?;
            
            if (root.isNotEmpty && suffixes?.isNotEmpty == true) {
              // Take first suffix (most countries have only one)
              final suffix = suffixes!.first.toString();
              final phoneCode = root.replaceFirst('+', '') + suffix;
              
              debugPrint('✅ REST Countries API: $countryName → Phone Code $phoneCode');
              return phoneCode;
            }
          }
        }
      } else {
        debugPrint('❌ REST Countries phone code API error: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('❌ Error getting phone code from REST Countries API: $e');
    }
    return null;
  }

  /// *** UPDATED: 100% API-based country detection with multiple fallbacks ***
  Future<Map<String, String>?> detectCountryAndPhoneCodeFromBranch(String? branchName) async {
    if (branchName == null || branchName.isEmpty) return null;
    
    final cacheKey = branchName.toLowerCase().trim();
    
    // Check if we have both country and phone code cached
    if (_branchCountryCache.containsKey(cacheKey) && 
        _countryToPhoneCodeCache.containsKey(_branchCountryCache[cacheKey]!)) {
      final cachedCountry = _branchCountryCache[cacheKey]!;
      final cachedPhoneCode = _countryToPhoneCodeCache[cachedCountry]!;
      debugPrint('🎯 Complete cache hit: $cachedCountry ($cachedPhoneCode) for $branchName');
      return {
        'country': cachedCountry,
        'phoneCode': cachedPhoneCode,
      };
    }
    
    debugPrint('=== 100% API-BASED COUNTRY + PHONE CODE DETECTION ===');
    debugPrint('Branch Name: "$branchName"');
    debugPrint('Using ONLY external APIs - NO hardcoded cities');
    
    _isDetectingCountry = true;
    notifyListeners();
    
    try {
      String? detectedCountry;
      
      // Method 1: Nominatim OpenStreetMap (primary)
      detectedCountry = await _tryGeocoding(branchName);
      
      // Method 2: REST Countries capital search (if Method 1 fails)
      if (detectedCountry == null) {
        detectedCountry = await _tryRestCountriesCapitalSearch(branchName);
      }
      
      // Method 3: Alternative geocoding services (if available)
      if (detectedCountry == null) {
        detectedCountry = await _tryAlternativeGeocoding(branchName);
      }
      
      // Method 4: Try with modified search terms
      if (detectedCountry == null) {
        debugPrint('🔄 Trying modified search terms for: $branchName');
        
        // Try removing common business suffixes
        final cleanedName = branchName
            .replaceAll(RegExp(r'\b(branch|office|store|shop|center|centre|ltd|llc|inc|corp|co)\b', caseSensitive: false), '')
            .trim();
            
        if (cleanedName.isNotEmpty && cleanedName != branchName) {
          debugPrint('🔍 Trying cleaned name: $cleanedName');
          detectedCountry = await _tryGeocoding(cleanedName);
        }
        
        // Try first word only (often the city name)
        if (detectedCountry == null) {
          final firstWord = branchName.split(' ').first;
          if (firstWord.length > 2 && firstWord != branchName) {
            debugPrint('🔍 Trying first word: $firstWord');
            detectedCountry = await _tryGeocoding(firstWord);
          }
        }
      }
      
      if (detectedCountry != null) {
        debugPrint('🎉 Country detected via API: $detectedCountry');
        
        // Step 2: Get phone code for detected country
        String? phoneCode = await _getPhoneCodeFromCountry(detectedCountry);
        
        if (phoneCode != null) {
          // Cache both results
          _branchCountryCache[cacheKey] = detectedCountry;
          _countryToPhoneCodeCache[detectedCountry] = phoneCode;
          _detectedCountryForCurrentBranch = detectedCountry;
          _detectedPhoneCodeForCurrentBranch = phoneCode;
          
          debugPrint('✅ Complete API detection & cached: $branchName → $detectedCountry ($phoneCode)');
          
          _isDetectingCountry = false;
          notifyListeners();
          
          return {
            'country': detectedCountry,
            'phoneCode': phoneCode,
          };
        } else {
          // Country detected but no phone code - use minimal fallback
          final fallbackCode = _getMinimalPhoneCodeFallback(detectedCountry);
          _branchCountryCache[cacheKey] = detectedCountry;
          _countryToPhoneCodeCache[detectedCountry] = fallbackCode;
          _detectedCountryForCurrentBranch = detectedCountry;
          _detectedPhoneCodeForCurrentBranch = fallbackCode;
          
          debugPrint('⚠️  Country detected but using minimal fallback phone code: $detectedCountry → $fallbackCode');
          
          _isDetectingCountry = false;
          notifyListeners();
          
          return {
            'country': detectedCountry,
            'phoneCode': fallbackCode,
          };
        }
      } else {
        debugPrint('❌ Could not detect country from branch via any API method: $branchName');
      }
      
      _isDetectingCountry = false;
      notifyListeners();
      
      return null;
      
    } catch (e) {
      debugPrint('❌ Error in API-based country + phone code detection: $e');
      _isDetectingCountry = false;
      notifyListeners();
      return null;
    }
  }

  /// *** MINIMAL fallback for phone codes - only most essential ones ***
  String _getMinimalPhoneCodeFallback(String countryName) {
    const minimalMapping = {
      'India': '91',
      'United States': '1',
      'United States of America': '1',
      'United Kingdom': '44',
      'United Arab Emirates': '971',
      'Saudi Arabia': '966',
      'China': '86',
    };
    
    final code = minimalMapping[countryName];
    if (code != null) {
      debugPrint('📞 Using minimal fallback phone code: $countryName → $code');
      return code;
    }
    
    debugPrint('⚠️  No phone code available for $countryName, using India default: 91');
    return '91'; // Final fallback
  }

  /// *** BACKWARD COMPATIBILITY: Original detectCountryFromBranch method ***
  Future<String?> detectCountryFromBranch(String? branchName) async {
    final result = await detectCountryAndPhoneCodeFromBranch(branchName);
    return result?['country'];
  }

  /// *** UPDATED: Enhanced default country logic with phone code support ***
  Future<Map<String, String>?> getDefaultCountryAndPhoneCodeForClient() async {
    debugPrint('=== GET DEFAULT COUNTRY + PHONE CODE (100% API-BASED) ===');
    debugPrint('Branch Country: $branchCountry');
    debugPrint('User Country: $userCountry');
    debugPrint('Employee Country: $empCountry');
    debugPrint('Branch Name: $branchName');
    
    // Priority 1: Use explicit country fields from login
    if (branchCountry != null && branchCountry!.isNotEmpty) {
      debugPrint('✅ Using explicit branch country: $branchCountry');
      final phoneCode = await _getPhoneCodeFromCountry(branchCountry!) ?? 
                       _getMinimalPhoneCodeFallback(branchCountry!);
      return {
        'country': branchCountry!,
        'phoneCode': phoneCode,
      };
    }
    
    if (userCountry != null && userCountry!.isNotEmpty) {
      debugPrint('✅ Using explicit user country: $userCountry');
      final phoneCode = await _getPhoneCodeFromCountry(userCountry!) ?? 
                       _getMinimalPhoneCodeFallback(userCountry!);
      return {
        'country': userCountry!,
        'phoneCode': phoneCode,
      };
    }
    
    if (empCountry != null && empCountry!.isNotEmpty) {
      debugPrint('✅ Using explicit employee country: $empCountry');
      final phoneCode = await _getPhoneCodeFromCountry(empCountry!) ?? 
                       _getMinimalPhoneCodeFallback(empCountry!);
      return {
        'country': empCountry!,
        'phoneCode': phoneCode,
      };
    }
    
    // Priority 2: Try 100% API-based detection from branch name
    if (branchName != null && branchName!.isNotEmpty) {
      debugPrint('🔄 Attempting 100% API-based detection for: $branchName');
      final dynamicResult = await detectCountryAndPhoneCodeFromBranch(branchName);
      
      if (dynamicResult != null) {
        debugPrint('🎯 API-based detection successful: ${dynamicResult['country']} (${dynamicResult['phoneCode']})');
        return dynamicResult;
      }
    }
    
    // Priority 3: Smart fallback with phone code
    String fallbackCountry = _getFallbackCountry();
    debugPrint('🔄 Using smart fallback: $fallbackCountry');
    final phoneCode = await _getPhoneCodeFromCountry(fallbackCountry) ?? 
                     _getMinimalPhoneCodeFallback(fallbackCountry);
    
    return {
      'country': fallbackCountry,
      'phoneCode': phoneCode,
    };
  }

  /// *** BACKWARD COMPATIBILITY: Original getDefaultCountryForClient method ***
  Future<String?> getDefaultCountryForClient() async {
    final result = await getDefaultCountryAndPhoneCodeForClient();
    return result?['country'];
  }

  String _getFallbackCountry() {
    // Smart fallback based on patterns in user data
    if (userName != null) {
      final userLower = userName!.toLowerCase();
      if (userLower.contains('.ae') || userLower.contains('uae')) {
        return 'United Arab Emirates';
      } else if (userLower.contains('.sa') || userLower.contains('saudi')) {
        return 'Saudi Arabia';
      } else if (userLower.contains('.qa') || userLower.contains('qatar')) {
        return 'Qatar';
      } else if (userLower.contains('.uk') || userLower.contains('.gb')) {
        return 'United Kingdom';
      } else if (userLower.contains('.us') || userLower.contains('usa')) {
        return 'United States';
      }
    }
    
    if (companyName != null) {
      final companyLower = companyName!.toLowerCase();
      if (companyLower.contains('llc') || companyLower.contains('emirates')) {
        return 'United Arab Emirates';
      }
    }
    
    return 'India'; // Final fallback
  }

  /// *** UPDATED: Minimal country code mapping - only for final fallback ***
  String getCountryCodeFromName(String countryName) {
    // Check API cache first
    if (_countryToPhoneCodeCache.containsKey(countryName)) {
      return _countryToPhoneCodeCache[countryName]!;
    }
    
    // Use minimal mapping as final fallback only
    final code = _getMinimalPhoneCodeFallback(countryName);
    _countryToPhoneCodeCache[countryName] = code;
    return code;
  }

  /// *** NEW: Get phone code with API detection ***
  Future<String> getPhoneCodeForCountry(String countryName) async {
    // Check cache first
    if (_countryToPhoneCodeCache.containsKey(countryName)) {
      return _countryToPhoneCodeCache[countryName]!;
    }
    
    // Try API detection first
    final apiPhoneCode = await _getPhoneCodeFromCountry(countryName);
    if (apiPhoneCode != null) {
      _countryToPhoneCodeCache[countryName] = apiPhoneCode;
      debugPrint('📞 API detected phone code: $countryName → $apiPhoneCode');
      return apiPhoneCode;
    }
    
    // Fall back to minimal mapping
    final fallbackCode = _getMinimalPhoneCodeFallback(countryName);
    _countryToPhoneCodeCache[countryName] = fallbackCode;
    return fallbackCode;
  }

  /// *** NEW: Clear country detection cache including phone codes ***
  void clearCountryDetectionCache() {
    _branchCountryCache.clear();
    _countryToPhoneCodeCache.clear();
    _detectedCountryForCurrentBranch = null;
    _detectedPhoneCodeForCurrentBranch = null;
    debugPrint('🧹 Country detection cache cleared (including phone codes)');
  }

  Future<Map<String, dynamic>> loginUser(String username, String password) async {
    final String? url = dotenv.env['LOGIN_URL'];
    
    if (url == null || apiKey == null) {
      return {'status': false, 'message': 'Configuration error: Missing URL or API key'};
    }

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'api_key': apiKey!,
          'user_name': username,
          'password': password,
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        userId = data['user_id']?.toString() ?? '';
        userName = data['user_name']?.toString() ?? '';
        employeeRefId = data['employee_ref_id']?.toString() ?? '';
        companyRef = data['company_ref']?.toString() ?? '';
        companyRefId = data['company_ref']?.toString() ?? ''; 
        companyName = data['companyname']?.toString() ?? '';
        branchName = data['Branch']?.toString() ?? '';
        salesPersonName = data['Sales_person']?.toString() ?? '';

        // *** ADDED: Extract country information ***
        branchCountry = data['branch_country']?.toString() ?? data['Branch_Country']?.toString();
        userCountry = data['user_country']?.toString() ?? data['User_Country']?.toString();
        empCountry = data['emp_country']?.toString() ?? data['Employee_Country']?.toString();
        branchCity = data['branch_city']?.toString() ?? data['Branch_City']?.toString();
        branchState = data['branch_state']?.toString() ?? data['Branch_State']?.toString();

        debugPrint('=== LOGIN SUCCESS ===');
        debugPrint('user_id: $userId');
        debugPrint('employee_ref_id: $employeeRefId');
        debugPrint('company_ref: $companyRef');
        debugPrint('=== COUNTRY INFO FROM LOGIN ===');
        debugPrint('Branch Country: $branchCountry');
        debugPrint('User Country: $userCountry');
        debugPrint('Employee Country: $empCountry');
        debugPrint('Branch City: $branchCity');
        debugPrint('Branch State: $branchState');
        debugPrint('==============================');

        if (userId!.isEmpty || employeeRefId!.isEmpty || companyRef!.isEmpty) {
          debugPrint('WARNING: Login returned empty session values');
          return {'status': false, 'message': 'Invalid login response - missing session data'};
        }
        
        _clearCallCache();
        _clearClientLovCache();
        _clearFollowupCache();
        clearCountryDetectionCache();
        
        await _storeSessionData();
        await _saveLastCredentials(username, password);

        // *** UPDATED: Start 100% API-based detection if no explicit country ***
        if ((branchCountry == null || branchCountry!.isEmpty) && 
            (userCountry == null || userCountry!.isEmpty) && 
            (empCountry == null || empCountry!.isEmpty) &&
            branchName != null && branchName!.isNotEmpty) {
          debugPrint('🔄 Starting 100% API-based country + phone code detection for branch: $branchName');
          // Start detection in background without blocking login
          detectCountryAndPhoneCodeFromBranch(branchName).then((result) {
            if (result != null) {
              debugPrint('🎯 Background API detection complete: ${result['country']} (${result['phoneCode']})');
            } else {
              debugPrint('!  Background API detection failed for: $branchName');
            }
          }).catchError((e) {
            debugPrint('Background country + phone code detection error: $e');
          });
        }

        notifyListeners();
        return {'status': true, 'message': data['message'], 'data': data};
      } else if (response.statusCode == 401) {
        return {'status': false, 'message': 'Invalid username or password'};
      } else {
        return {'status': false, 'message': 'Login failed: ${response.statusCode}'};
      }
    } on http.ClientException catch (e) {
      return {'status': false, 'message': 'Network error: Please check your connection'};
    } catch (e) {
      debugPrint('Login error: $e');
      return {'status': false, 'message': 'Login failed. Please try again.'};
    }
  }

  Future<void> _storeSessionData() async {
    await storage.write(key: 'userId', value: userId);
    await storage.write(key: 'userName', value: userName);
    await storage.write(key: 'employeeRefId', value: employeeRefId);
    await storage.write(key: 'companyRef', value: companyRef);
    await storage.write(key: 'companyRefId', value: companyRefId);
    await storage.write(key: 'companyName', value: companyName);
    await storage.write(key: 'branchName', value: branchName);
    await storage.write(key: 'salesPersonName', value: salesPersonName);
    
    await storage.write(key: 'branchCountry', value: branchCountry);
    await storage.write(key: 'userCountry', value: userCountry);
    await storage.write(key: 'empCountry', value: empCountry);
    await storage.write(key: 'branchCity', value: branchCity);
    await storage.write(key: 'branchState', value: branchState);
    
    await storage.write(key: 'detectedBranchCountry', value: _detectedCountryForCurrentBranch);
    await storage.write(key: 'detectedBranchPhoneCode', value: _detectedPhoneCodeForCurrentBranch);
  }

  Future<void> _saveLastCredentials(String username, String password) async {
    try {
      await storage.write(key: 'lastUsername', value: username);
      await storage.write(key: 'lastPassword', value: password);
      lastUsername = username;
      lastPassword = password;
    } catch (e) {
      debugPrint('Error saving last credentials: $e');
    }
  }

  Future<void> loadLastCredentials() async {
    try {
      lastUsername = await storage.read(key: 'lastUsername');
      lastPassword = await storage.read(key: 'lastPassword');
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading last credentials: $e');
    }
  }

  Future<void> loadSession() async {
    try {
      userId = await storage.read(key: 'userId');
      userName = await storage.read(key: 'userName');
      employeeRefId = await storage.read(key: 'employeeRefId');
      companyRef = await storage.read(key: 'companyRef');
      companyRefId = await storage.read(key: 'companyRefId');
      companyName = await storage.read(key: 'companyName');
      branchName = await storage.read(key: 'branchName');
      salesPersonName = await storage.read(key: 'salesPersonName');
      
      branchCountry = await storage.read(key: 'branchCountry');
      userCountry = await storage.read(key: 'userCountry');
      empCountry = await storage.read(key: 'empCountry');
      branchCity = await storage.read(key: 'branchCity');
      branchState = await storage.read(key: 'branchState');
      
      _detectedCountryForCurrentBranch = await storage.read(key: 'detectedBranchCountry');
      _detectedPhoneCodeForCurrentBranch = await storage.read(key: 'detectedBranchPhoneCode');
      
      final prefs = await SharedPreferences.getInstance();
      final savedTheme = prefs.getString('theme_mode') ?? 'system';
      _themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == savedTheme,
        orElse: () => ThemeMode.system,
      );
      
      await loadLastCredentials();
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading session: $e');
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_mode', mode.name);
    notifyListeners();
  }

  Future<void> clearSession() async {
    try {
      userId = null;
      userName = null;
      employeeRefId = null;
      companyRef = null;
      companyRefId = null;
      companyName = null;
      branchName = null;
      salesPersonName = null;
      
      branchCountry = null;
      userCountry = null;
      empCountry = null;
      branchCity = null;
      branchState = null;
      _detectedCountryForCurrentBranch = null;
      _detectedPhoneCodeForCurrentBranch = null;
      _isDetectingCountry = false;
      
      await storage.delete(key: 'userId');
      await storage.delete(key: 'userName');
      await storage.delete(key: 'employeeRefId');
      await storage.delete(key: 'companyRef');
      await storage.delete(key: 'companyRefId');
      await storage.delete(key: 'companyName');
      await storage.delete(key: 'branchName');
      await storage.delete(key: 'salesPersonName');
      
      await storage.delete(key: 'branchCountry');
      await storage.delete(key: 'userCountry');
      await storage.delete(key: 'empCountry');
      await storage.delete(key: 'branchCity');
      await storage.delete(key: 'branchState');
      await storage.delete(key: 'detectedBranchCountry');
      await storage.delete(key: 'detectedBranchPhoneCode');
      
      _clearCallCache();
      _clearClientLovCache();
      _clearFollowupCache();
      clearCountryDetectionCache();
      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing session: $e');
    }
  }

  Future<void> clearAllData() async {
    try {
      userId = null;
      userName = null;
      employeeRefId = null;
      companyRef = null;
      companyRefId = null;
      companyName = null;
      branchName = null;
      salesPersonName = null;
      lastUsername = null;
      lastPassword = null;
      _themeMode = ThemeMode.system;
      
      branchCountry = null;
      userCountry = null;
      empCountry = null;
      branchCity = null;
      branchState = null;
      _detectedCountryForCurrentBranch = null;
      _detectedPhoneCodeForCurrentBranch = null;
      _isDetectingCountry = false;
      
      await storage.deleteAll();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('theme_mode');
      
      _clearCallCache();
      _clearClientLovCache();
      _clearFollowupCache();
      clearCountryDetectionCache();
      notifyListeners();
    } catch (e) {
      debugPrint('Error clearing all data: $e');
    }
  }

  Future<void> saveLoginData({
    required String salesPerson,
    required String company,
    required String branch,
    String? companyRefValue,
    String? userIdValue,
    String? userNameValue,
    String? employeeRefIdValue,
  }) async {
    try {
      salesPersonName = salesPerson;
      companyName = company;
      branchName = branch;
      
      if (companyRefValue != null) {
        companyRef = companyRefValue;
        companyRefId = companyRefValue; 
      }
      if (userIdValue != null) userId = userIdValue;
      if (userNameValue != null) userName = userNameValue;
      if (employeeRefIdValue != null) employeeRefId = employeeRefIdValue;
      await _storeSessionData();
      
      notifyListeners();
    } catch (e) {
      debugPrint('Error saving login data: $e');
    }
  }

  Map<String, String?> getBranchLocationDetails() {
    return {
      'country': branchCountry ?? _detectedCountryForCurrentBranch,
      'detectedCountry': _detectedCountryForCurrentBranch,
      'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
      'city': branchCity,
      'state': branchState,
      'branch': branchName,
      'isDetecting': _isDetectingCountry.toString(),
    };
  }

  Map<String, bool> checkEnvironmentUrls() {
    return {
      'LOGIN_URL': dotenv.env['LOGIN_URL'] != null,
      'CALL_LIST_URL': dotenv.env['CALL_LIST_URL'] != null,
      'CALL_ENTRY_URL': dotenv.env['CALL_ENTRY_URL'] != null,
      'CLIENT_LIST_URL': dotenv.env['CLIENT_LIST_URL'] != null,
      'CLIENT_CREATE_URL': dotenv.env['CLIENT_CREATE_URL'] != null,
      'CLIENT_LIST_LOV_URL': dotenv.env['CLIENT_LIST_LOV_URL'] != null,
      'CALL_ACTIVITY_LIST_URL': dotenv.env['CALL_ACTIVITY_LIST_URL'] != null,
      'FOLLOWUP_LIST_URL': dotenv.env['FOLLOWUP_LIST_URL'] != null,
      'OUTSTANDING_LIST_URL': dotenv.env['OUTSTANDING_LIST_URL'] != null,
    };
  }

  List<String> getMissingEnvironmentUrls() {
    final urlCheck = checkEnvironmentUrls();
    return urlCheck.entries
        .where((entry) => !entry.value)
        .map((entry) => entry.key)
        .toList();
  }

  Future<Map<String, String>> getHeaders({Map<String, String>? extraHeaders}) async {
    await loadSession();

    final headers = {
      'api_key': apiKey ?? '',
      'company_ref': companyRef ?? '',
      'user_id': userId ?? '',
      'emp_salesperson_id': employeeRefId ?? '',
      'Content-Type': 'application/json',
      if (extraHeaders != null) ...extraHeaders,
    };

    return headers;
  }

  String _formatDate(String date) {
    try {
      if (date.contains('-') && date.length <= 11 && 
          RegExp(r'^\d{2}-[A-Z]{3}-\d{2}$').hasMatch(date.toUpperCase())) {
        return date.toUpperCase(); 
      }
      final DateTime dt = DateTime.parse(date);
      return DateFormat('dd-MMM-yy').format(dt).toUpperCase(); 
    } catch (e) {
      debugPrint('Date formatting error: $e');
      return date.toUpperCase();
    }
  }

  String _convertFollowupDate(String originalDate) {
    if (originalDate.isEmpty) {
      return DateTime.now().toIso8601String();
    }
    
    try {
      final parts = originalDate.split('-');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final monthStr = parts[1].toUpperCase();
        final year = int.parse(parts[2]);
        
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        final fullYear = year < 100 ? 2000 + year : year;
        
        return DateTime(fullYear, month, day).toIso8601String();
      }
      
      return DateTime.parse(originalDate).toIso8601String();
    } catch (e) {
      debugPrint('Error converting date $originalDate: $e');
      return DateTime.now().toIso8601String();
    }
  }

  DateTime? _parseCallDate(dynamic callDate) {
    if (callDate == null || callDate.toString().isEmpty) return null;
    
    try {
      final dateStr = callDate.toString().trim();
      if (dateStr.contains('-') && dateStr.length <= 11) {
        final parts = dateStr.split('-');
        if (parts.length == 3) {
          final day = int.parse(parts[0]);
          final monthStr = parts[1].toUpperCase();
          final year = int.parse(parts[2]);
          
          const monthMap = {
            'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
            'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
          };
          
          final month = monthMap[monthStr] ?? 1;
          final fullYear = year < 100 ? 2000 + year : year;
          
          return DateTime(fullYear, month, day);
        }
      }
      return DateTime.parse(dateStr);
    } catch (e) {
      debugPrint('Error parsing call date: $callDate - $e');
    }
    
    return null;
  }

  DateTime _parseOracleDate(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final monthStr = parts[1].toUpperCase();
        final year = int.parse(parts[2]);
        
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        final fullYear = year < 100 ? 2000 + year : year;
        
        return DateTime(fullYear, month, day);
      }
      
      return DateTime.parse(dateStr);
    } catch (e) {
      debugPrint('Error parsing Oracle date format $dateStr: $e');
      return DateTime.now();
    }
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
           date1.month == date2.month &&
           date1.day == date2.day;
  }

  Map<String, dynamic> _handleHttpError(http.Response response, String operation) {
    try {
      final responseData = jsonDecode(response.body);
      String message = responseData['message']?.toString() ?? 'Operation failed';
      
      debugPrint('=== HTTP ERROR ANALYSIS ===');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Message: $message');
      debugPrint('Response Data: $responseData');
    
      if (message.toLowerCase().contains('record_status') || 
          message.toLowerCase().contains('status') ||
          response.body.toLowerCase().contains('record_status')) {
        debugPrint('🎯 ERROR RELATED TO RECORD_STATUS DETECTED');
        debugPrint('   Full error context: ${response.body}');
      }
      debugPrint('========================');
      
      if (message.contains('ORA-01400') || message.contains('cannot insert NULL')) {
        return {'success': false, 'message': 'Session expired or required field missing. Please login again.', 'type': 'session_error'};
      } else if (message.contains('ORA-') || message.contains('ERROR in ORG')) {
        return {'success': false, 'message': 'Database error occurred. Please try again.', 'type': 'database_error'};
      }
      
      switch (response.statusCode) {
        case 401:
          return {'success': false, 'message': 'Session expired. Please login again.', 'type': 'auth_error'};
        case 403:
          return {'success': false, 'message': 'Access denied.', 'type': 'auth_error'};
        case 422:
          return {'success': false, 'message': 'Validation error: $message', 'type': 'validation_error'};
        case 500:
          if (message.contains('ORA-') || message.contains('ERROR')) {
            return {'success': false, 'message': 'Database constraint error. Please check your session and try again.', 'type': 'database_error'};
          }
          return {'success': false, 'message': 'Server error occurred.', 'type': 'server_error'};
        default:
          return {'success': false, 'message': message, 'type': 'http_error', 'status_code': response.statusCode};
      }
    } catch (e) {
      debugPrint('Error parsing error response: $e');
      debugPrint('Raw response body: ${response.body}');
      return {'success': false, 'message': '$operation failed', 'type': 'parse_error'};
    }
  }

  DateTime _getSundayWeekStart(DateTime date) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final daysSinceSunday = normalizedDate.weekday % 7;
    return normalizedDate.subtract(Duration(days: daysSinceSunday));
  }

  int _getSundayWeekdayIndex(DateTime date) {
    return date.weekday % 7;
  }

  void _clearCallCache() {
    _callDataCache.clear();
    _lastCallDataFetch = null;
    debugPrint('🗑️  Call data cache cleared');
  }

  void _clearClientLovCache() {
    _clientLovCache = null;
    _lastClientLovFetch = null;
    debugPrint('🗑️  Client LOV cache cleared');
  }

  void _clearFollowupCache() {
    _followupDataCache = null;
    _lastFollowupDataFetch = null;
    debugPrint('🗑️  Followup data cache cleared');
  }

  bool _isClientLovCacheValid({Duration validity = const Duration(minutes: 10)}) {
    if (_clientLovCache == null || _lastClientLovFetch == null) {
      return false;
    }
    return DateTime.now().difference(_lastClientLovFetch!) < validity;
  }

  bool _isFollowupCacheValid({Duration validity = const Duration(minutes: 5)}) {
    if (_followupDataCache == null || _lastFollowupDataFetch == null) {
      return false;
    }
    return DateTime.now().difference(_lastFollowupDataFetch!) < validity;
  }

  bool _isCacheValid(String cacheKey, {Duration validity = const Duration(minutes: 5)}) {
    if (!_callDataCache.containsKey(cacheKey) || _lastCallDataFetch == null) {
      return false;
    }
    return DateTime.now().difference(_lastCallDataFetch!) < validity;
  }

  String _generateCacheKey(String? fromDate, String? toDate) {
    return '${fromDate ?? 'null'}_${toDate ?? 'null'}';
  }

  // NEW METHOD: Get Client List LOV
  Future<List<Map<String, dynamic>>> getClientListLov({bool forceRefresh = false}) async {
    try {
      if (!forceRefresh && _isClientLovCacheValid()) {
        debugPrint('✅ Returning cached client LOV data: ${_clientLovCache!.length} clients');
        return _clientLovCache!;
      }

      await loadSession();
      
      final String? url = dotenv.env['CLIENT_LIST_LOV_URL'];
      
      if (url == null || !hasValidSession) {
        debugPrint('❌ CLIENT_LIST_LOV_URL not found in environment or invalid session');
        return [];
      }
      
      final headers = await getHeaders();
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        if (data is List) {
          final clients = List<Map<String, dynamic>>.from(data);
          _clientLovCache = clients;
          _lastClientLovFetch = DateTime.now();
          return clients;
        } else if (data is Map && data.containsKey('message')) {
          final clients = List<Map<String, dynamic>>.from(data['message'] ?? []);
          _clientLovCache = clients;
          _lastClientLovFetch = DateTime.now();
          return clients;
        }
      }
      
      return [];
    } catch (e) {
      debugPrint('❌ Exception in getClientListLov: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> searchClientLov(String searchTerm, {bool forceRefresh = false}) async {
    try {
      if (searchTerm.trim().isEmpty) {
        return await getClientListLov(forceRefresh: forceRefresh);
      }

      final allClients = await getClientListLov(forceRefresh: forceRefresh);
      final searchTermLower = searchTerm.toLowerCase().trim();
      
      final filteredClients = allClients.where((client) {
        final clientName = (client['Client_name'] ?? client['client_name'] ?? '').toString().toLowerCase();
        return clientName.contains(searchTermLower);
      }).toList();
      
      return filteredClients;
    } catch (e) {
      debugPrint('❌ Error in searchClientLov: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>?> getClientLovById(int clientId, {bool forceRefresh = false}) async {
    try {
      final allClients = await getClientListLov(forceRefresh: forceRefresh);
      
      final client = allClients.firstWhere(
        (client) => (client['client_id'] ?? 0) == clientId,
        orElse: () => {},
      );
      
      return client.isNotEmpty ? client : null;
    } catch (e) {
      debugPrint('❌ Error in getClientLovById: $e');
      return null;
    }
  }

  Future<bool> checkClientExistsInLov(String clientName, {bool forceRefresh = false}) async {
    try {
      if (clientName.trim().isEmpty) return false;
      
      final searchResults = await searchClientLov(clientName, forceRefresh: forceRefresh);
      
      final exactMatch = searchResults.any((client) {
        final name = (client['Client_name'] ?? client['client_name'] ?? '').toString();
        return name.toLowerCase().trim() == clientName.toLowerCase().trim();
      });
      
      return exactMatch;
    } catch (e) {
      debugPrint('❌ Error in checkClientExistsInLov: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getCallActivities() async {
    try {
      await loadSession();
      
      final String? url = dotenv.env['CALL_ACTIVITY_LIST_URL'];
      
      if (url == null || !hasValidSession) {
        return [];
      }
      
      final headers = await getHeaders();
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        if (data['message'] != null && data['message'] is List) {
          final activities = List<Map<String, dynamic>>.from(data['message']);
          return activities;
        }
      }
      
      return [];
    } catch (e) {
      debugPrint('❌ Exception in getCallActivities: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> getCalls({
    String? fromDate, 
    String? toDate, 
    bool forceRefresh = false,
    bool enableCache = true,
  }) async {
    await loadSession();
    final String? url = dotenv.env['CALL_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      return [];
    }

    try {
      final String from = _formatDate(fromDate ?? '2022-01-01');
      final String to = _formatDate(toDate ?? '2026-12-31');
      final String cacheKey = _generateCacheKey(from, to);
      
      if (enableCache && !forceRefresh && _isCacheValid(cacheKey)) {
        final cachedData = _callDataCache[cacheKey]!;
        return cachedData;
      }

      final headers = await getHeaders(extraHeaders: {
        'from_date': from,
        'to_date': to,
      });

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final calls = List<Map<String, dynamic>>.from(data['message'] ?? []);
        
        final parsedCalls = calls.where((call) {
          final callDateStr = call['call_date']?.toString() ?? 
                             call['date']?.toString() ?? 
                             call['Date']?.toString();
          
          if (callDateStr == null) return false;
          
          final callDate = _parseCallDate(callDateStr);
          if (callDate == null) return false;
          
          final fromDateTime = _parseCallDate(from);
          final toDateTime = _parseCallDate(to);
          
          if (fromDateTime != null && toDateTime != null) {
            return callDate.isAtSameMomentAs(fromDateTime) || 
                   callDate.isAtSameMomentAs(toDateTime) ||
                   (callDate.isAfter(fromDateTime) && callDate.isBefore(toDateTime.add(Duration(days: 1))));
          }
          
          return true;
        }).toList();
        
        if (enableCache) {
          _callDataCache[cacheKey] = parsedCalls;
          _lastCallDataFetch = DateTime.now();
        }
        
        return parsedCalls;
      }
    } catch (e) {
      debugPrint('❌ Error in getCalls: $e');
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> getCallsForDate(DateTime date, {bool forceRefresh = false}) async {
    try {
      final weekStart = _getSundayWeekStart(date);
      final weekEnd = weekStart.add(const Duration(days: 6));
      
      final allCalls = await getCalls(
        fromDate: weekStart.toIso8601String(),
        toDate: weekEnd.toIso8601String(),
        forceRefresh: forceRefresh,
      );

      final dateSpecificCalls = allCalls.where((call) {
        final callDate = _parseCallDate(call['call_date'] ?? call['date'] ?? call['Date']);
        if (callDate == null) return false;
        return _isSameDay(callDate, date);
      }).toList();

      return dateSpecificCalls;
    } catch (e) {
      debugPrint('❌ Error in getCallsForDate: $e');
      return [];
    }
  }

  Future<int> getCallCountForDate(DateTime date, {bool forceRefresh = false}) async {
    try {
      final calls = await getCallsForDate(date, forceRefresh: forceRefresh);
      return calls.length;
    } catch (e) {
      debugPrint('❌ Error in getCallCountForDate: $e');
      return 0;
    }
  }

  Future<Map<DateTime, int>> getCallCountsForDateRange(
    DateTime startDate, 
    DateTime endDate, {
    bool forceRefresh = false,
  }) async {
    try {
      final calls = await getCalls(
        fromDate: startDate.toIso8601String(),
        toDate: endDate.toIso8601String(),
        forceRefresh: forceRefresh,
      );

      Map<DateTime, int> dailyCounts = {};

      for (var call in calls) {
        try {
          final callDateStr = call['call_date']?.toString() ?? 
                             call['date']?.toString() ?? 
                             call['Date']?.toString();
          
          if (callDateStr != null) {
            final callDate = _parseCallDate(callDateStr);
            if (callDate != null) {
              final normalizedDate = DateTime(callDate.year, callDate.month, callDate.day);
              dailyCounts[normalizedDate] = (dailyCounts[normalizedDate] ?? 0) + 1;
            }
          }
        } catch (e) {
          debugPrint('Error processing call date: $e');
        }
      }

      return dailyCounts;
    } catch (e) {
      debugPrint('❌ Error in getCallCountsForDateRange: $e');
      return {};
    }
  }

  // *** UPDATED: getClients method to ensure proper field mapping ***
  Future<List<Map<String, dynamic>>> getClients() async {
    await loadSession();
    final String? url = dotenv.env['CLIENT_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      return [];
    }

    try {
      final headers = await getHeaders();
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final rawClients = List<Map<String, dynamic>>.from(data['message'] ?? []);
        
        // Transform the data to match the expected structure
        final transformedClients = rawClients.map((item) {
          return {
            'Client': item['Client']?.toString() ?? '',
            'door_no': item['door_no']?.toString() ?? '',
            'building': item['building']?.toString() ?? '',
            'street': item['street']?.toString() ?? '',
            'area': item['area']?.toString() ?? '',
            'city': item['city']?.toString() ?? '',
            'state': item['state']?.toString() ?? '',
            'Country': item['Country']?.toString() ?? '',
            'zip_code': item['zip_code']?.toString() ?? '',
            'phone': item['phone']?.toString() ?? '',
            'mobile': item['mobile']?.toString() ?? '',
            'email': item['email']?.toString() ?? '',
            'vat_no': item['vat_no']?.toString() ?? '',
            'state_code': item['state_code']?.toString() ?? '',
            'gstin_registered': item['gstin_registered']?.toString() ?? '',
            'gstin': item['gstin']?.toString() ?? '',
            'rcm_applicable': item['rcm_applicable']?.toString() ?? '',
            'Ref_id': item['Ref_id']?.toString() ?? '',
            'Record_Status': item['Record_Status']?.toString() ?? 'PENDING',
            'Remarks': item['Remarks']?.toString() ?? '',
            'ContactName': item['ContactName']?.toString() ?? '',
            'Contact_Person': item['Contact_Person']?.toString() ?? '',
          };
        }).toList();
        
        debugPrint('=== CLIENT API RESPONSE DEBUG ===');
        debugPrint('Total clients received: ${transformedClients.length}');
        if (transformedClients.isNotEmpty) {
          debugPrint('Sample client from API:');
          var sample = transformedClients.first;
          debugPrint('  Client: ${sample['Client']}');
          debugPrint('  Ref_id: ${sample['Ref_id']}');
          debugPrint('  City: ${sample['city']}');
          debugPrint('  Country: ${sample['Country']}');
        }
        debugPrint('================================');
        
        return transformedClients;
      } else {
        debugPrint('❌ getClients API error: ${response.statusCode}');
        debugPrint('Response body: ${response.body}');
      }
    } catch (e) {
      debugPrint('❌ Error getClients: $e');
    }
    return [];
  }

  /// *** FIXED: Enhanced followup data fetching with static date range ***
  Future<List<Map<String, dynamic>>> getFollowups({
    String? fromDate,
    String? toDate,
  }) async {
    await loadSession();
    final String? url = dotenv.env['FOLLOWUP_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      debugPrint('❌ FOLLOWUP_LIST_URL not found or invalid session');
      return [];
    }

    try {
      // *** FIXED: Use same static date range as dashboard/reminder ***
      final String from = fromDate ?? '01-JAN-22';
      final String to = toDate ?? '31-DEC-27';

      debugPrint('=== FOLLOWUP API REQUEST ===');
      debugPrint('URL: $url');
      debugPrint('From Date: $from');
      debugPrint('To Date: $to');
      debugPrint('==========================');

      final headers = await getHeaders(extraHeaders: {
        'from_date': from,
        'to_date': to,
      });

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      debugPrint('=== FOLLOWUP API RESPONSE ===');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body: ${response.body}');
      debugPrint('============================');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Handle the {"message": [...]} structure
        if (data is Map<String, dynamic> && data.containsKey('message')) {
          final messageData = data['message'];
          if (messageData is List) {
            final followups = List<Map<String, dynamic>>.from(messageData);
            debugPrint('✅ Extracted ${followups.length} followups from message array');
            return followups;
          }
        }
        
        // Handle direct array response
        if (data is List) {
          final followups = List<Map<String, dynamic>>.from(data);
          debugPrint('✅ Direct array response with ${followups.length} followups');
          return followups;
        }
        
        debugPrint('⚠️  Unexpected response structure: ${data.runtimeType}');
        return [];
      } else {
        debugPrint('❌ Followup API error: ${response.statusCode}');
        debugPrint('Error response: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ Exception in getFollowups: $e');
      return [];
    }
  }

  /// *** FIXED: Dashboard followup data with static date range ***
  Future<List<Map<String, dynamic>>> getFollowupData({bool forceRefresh = false}) async {
    try {
      debugPrint('=== GETTING FOLLOWUP DATA FOR DASHBOARD ===');
      
      // Check cache first
      if (!forceRefresh && _isFollowupCacheValid()) {
        debugPrint('✅ Returning cached followup data: ${_followupDataCache!.length} followups');
        return _followupDataCache!;
      }
      
      await loadSession();
      
      if (!hasValidSession) {
        debugPrint('❌ Invalid session for followup data');
        return [];
      }

      // *** FIXED: Use static date range matching dashboard ***
      debugPrint('Date range: 01-JAN-22 to 31-DEC-27 (static)');
      
      final rawFollowups = await getFollowups(
        fromDate: '01-JAN-22',
        toDate: '31-DEC-27',
      );

      debugPrint('Raw followups received: ${rawFollowups.length}');

      final transformedFollowups = rawFollowups.map((followup) {
        final originalDate = followup['followup date']?.toString() ?? '';
        final convertedDate = _convertFollowupDate(originalDate);
        
        final transformed = {
          'id': '${followup['Client']}_${followup['followup date']}_${DateTime.now().millisecondsSinceEpoch}',
          'clientName': followup['Client']?.toString() ?? 'Unknown Client',
          'date': convertedDate,
          'originalDate': originalDate,
          'time': '00:00',
          'status': 'pending',
          'remarks': followup['description']?.toString() ?? 'No description',
          'type': 'follow-up',
          'priority': followup['Priority']?.toString() ?? 'N/A',
          'activity': followup['followup activity']?.toString() ?? 'No activity',
          'action': followup['followup Action']?.toString() ?? 'No action',
          'backgroundColor': followup['background_color']?.toString() ?? '#795548',
          'createdOn': followup['created on']?.toString() ?? '',
          // Store original data for detailed view
          'original': followup,
        };
        
        debugPrint('Transformed followup: ${transformed['clientName']} - ${transformed['originalDate']} -> ${transformed['date']}');
        
        return transformed;
      }).toList();

      // Cache the transformed data
      _followupDataCache = transformedFollowups;
      _lastFollowupDataFetch = DateTime.now();

      debugPrint('✅ Transformed ${transformedFollowups.length} followups for dashboard');
      return transformedFollowups;
      
    } catch (e) {
      debugPrint('❌ Error in getFollowupData: $e');
      return [];
    }
  }

  /// *** NEW: Get today's followups with proper filtering ***
  Future<List<Map<String, dynamic>>> getTodayFollowups({bool forceRefresh = false}) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      debugPrint('=== GETTING TODAY FOLLOWUPS ===');
      debugPrint('Today: $today');
      
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      debugPrint('Total followups: ${allFollowups.length}');
      
      final todayFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          final isToday = followupDay.isAtSameMomentAs(today);
          
          if (isToday) {
            debugPrint('Found today followup: ${followup['clientName']} - ${followup['originalDate']}');
          }
          
          return isToday;
        } catch (e) {
          debugPrint('Error parsing followup date: ${followup['date']} - $e');
          return false;
        }
      }).toList();

      // Sort by time
      todayFollowups.sort((a, b) {
        final timeA = a['time']?.toString() ?? '00:00';
        final timeB = b['time']?.toString() ?? '00:00';
        return timeA.compareTo(timeB);
      });

      debugPrint('✅ Found ${todayFollowups.length} followups for today');
      return todayFollowups;
      
    } catch (e) {
      debugPrint('❌ Error in getTodayFollowups: $e');
      return [];
    }
  }

  /// *** NEW: Get overdue followups ***
  Future<List<Map<String, dynamic>>> getOverdueFollowups({bool forceRefresh = false}) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      debugPrint('=== GETTING OVERDUE FOLLOWUPS ===');
      
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
      final overdueFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          final isOverdue = followupDay.isBefore(today) && 
                 (followup['status']?.toString().toLowerCase() != 'completed');
          
          if (isOverdue) {
            debugPrint('Found overdue followup: ${followup['clientName']} - ${followup['originalDate']}');
          }
          
          return isOverdue;
        } catch (e) {
          debugPrint('Error parsing overdue followup date: ${followup['date']} - $e');
          return false;
        }
      }).toList();

      // Sort by date (oldest first)
      overdueFollowups.sort((a, b) {
        try {
          final dateA = DateTime.parse(a['date']?.toString() ?? '');
          final dateB = DateTime.parse(b['date']?.toString() ?? '');
          return dateA.compareTo(dateB);
        } catch (e) {
          return 0;
        }
      });

      debugPrint('✅ Found ${overdueFollowups.length} overdue followups');
      return overdueFollowups;
      
    } catch (e) {
      debugPrint('❌ Error in getOverdueFollowups: $e');
      return [];
    }
  }

  /// *** NEW: Get upcoming followups ***
  Future<List<Map<String, dynamic>>> getUpcomingFollowups({
    int days = 7,
    bool forceRefresh = false,
  }) async {
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final futureDate = today.add(Duration(days: days));
      
      debugPrint('=== GETTING UPCOMING FOLLOWUPS ===');
      debugPrint('Range: $today to $futureDate');
      
      final allFollowups = await getFollowupData(forceRefresh: forceRefresh);
      
      final upcomingFollowups = allFollowups.where((followup) {
        try {
          final followupDate = DateTime.parse(followup['date']?.toString() ?? '');
          final followupDay = DateTime(followupDate.year, followupDate.month, followupDate.day);
          final isUpcoming = followupDay.isAfter(today) && followupDay.isBefore(futureDate);
          
          if (isUpcoming) {
            debugPrint('Found upcoming followup: ${followup['clientName']} - ${followup['originalDate']}');
          }
          
          return isUpcoming;
        } catch (e) {
          debugPrint('Error parsing upcoming followup date: ${followup['date']} - $e');
          return false;
        }
      }).toList();

      // Sort by date (soonest first)
      upcomingFollowups.sort((a, b) {
        try {
          final dateA = DateTime.parse(a['date']?.toString() ?? '');
          final dateB = DateTime.parse(b['date']?.toString() ?? '');
          return dateA.compareTo(dateB);
        } catch (e) {
          return 0;
        }
      });

      debugPrint('✅ Found ${upcomingFollowups.length} upcoming followups');
      return upcomingFollowups;
      
    } catch (e) {
      debugPrint('❌ Error in getUpcomingFollowups: $e');
      return [];
    }
  }

  /// *** NEW: Enhanced followup statistics ***
  Future<Map<String, dynamic>> getFollowupStats({bool forceRefresh = false}) async {
    try {
      debugPrint('=== CALCULATING FOLLOWUP STATS ===');
      
      final results = await Future.wait([
        getTodayFollowups(forceRefresh: forceRefresh),
        getOverdueFollowups(forceRefresh: forceRefresh), 
        getUpcomingFollowups(forceRefresh: forceRefresh),
      ]);

      final todayItems = results[0];
      final overdueItems = results[1];
      final upcomingItems = results[2];

      final stats = {
        'today': todayItems.length,
        'overdue': overdueItems.length,
        'upcoming': upcomingItems.length,
        'total': todayItems.length + overdueItems.length + upcomingItems.length,
        'todayItems': todayItems.take(3).toList(),
        'overdueItems': overdueItems.take(3).toList(),
        'upcomingItems': upcomingItems.take(3).toList(),
        'hasUrgent': overdueItems.isNotEmpty || todayItems.isNotEmpty,
        'urgentCount': overdueItems.length + todayItems.length,
        'lastUpdated': DateTime.now().toIso8601String(),
      };

      debugPrint('✅ Followup stats: ${stats['total']} total, ${stats['today']} today, ${stats['overdue']} overdue');
      return stats;
      
    } catch (e) {
      debugPrint('❌ Error in getFollowupStats: $e');
      return {
        'today': 0,
        'overdue': 0,
        'upcoming': 0,
        'total': 0,
        'todayItems': [],
        'overdueItems': [],
        'upcomingItems': [],
        'hasUrgent': false,
        'urgentCount': 0,
        'lastUpdated': DateTime.now().toIso8601String(),
      };
    }
  }

  /// *** NEW: Method specifically for dashboard compatibility ***  
  Future<List<Map<String, dynamic>>> getFollowUpList({bool forceRefresh = false}) async {
    try {
      debugPrint('🔄 getFollowUpList called for dashboard with forceRefresh: $forceRefresh');
      
      // Use the enhanced getFollowupData method
      final followups = await getFollowupData(forceRefresh: forceRefresh);
      
      debugPrint('✅ getFollowUpList returning ${followups.length} items for dashboard');
      return followups;
      
    } catch (e) {
      debugPrint('❌ Error in getFollowUpList: $e');
      return [];
    }
  }

  /// *** NEW: Parse followup date string to DateTime ***
  DateTime? _parseFollowupDate(String followupDate) {
    if (followupDate.isEmpty || followupDate == 'N/A') return null;
    
    try {
      final parts = followupDate.split('-');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final monthStr = parts[1].toUpperCase();
        final year = int.parse(parts[2]);
        
        const monthMap = {
          'JAN': 1, 'FEB': 2, 'MAR': 3, 'APR': 4, 'MAY': 5, 'JUN': 6,
          'JUL': 7, 'AUG': 8, 'SEP': 9, 'OCT': 10, 'NOV': 11, 'DEC': 12
        };
        
        final month = monthMap[monthStr] ?? 1;
        final fullYear = year < 100 ? 2000 + year : year;
        return DateTime(fullYear, month, day);
      }
      // Try ISO format
      if (followupDate.contains('T') || followupDate.contains('Z')) {
        return DateTime.parse(followupDate);
      }
      
      return null;
    } catch (e) {
      debugPrint('Error parsing followup date: $followupDate, error: $e');
      return null;
    }
  }

  /// *** NEW: Format followup date for display ***
  String formatFollowupDate(String? dateString) {
    if (dateString == null || dateString.isEmpty || dateString == 'null') {
      return 'Not set';
    }
    
    try {
      // Handle DD-MMM-YY format (e.g., "07-NOV-25")
      if (dateString.contains('-') && dateString.length <= 10) {
        final parts = dateString.split('-');
        if (parts.length == 3) {
          final day = parts[0].padLeft(2, '0');
          final month = parts[1].toUpperCase();
          final year = parts[2];
          return '$day-$month-$year';
        }
      }
      
      // Handle ISO format
      if (dateString.contains('T') || dateString.contains('Z')) {
        final date = DateTime.parse(dateString);
        return DateFormat('dd-MMM-yy').format(date).toUpperCase();
      }
      
      return dateString;
    } catch (e) {
      debugPrint('Error formatting followup date: $dateString - $e');
      return dateString;
    }
  }

  /// *** NEW: Check if followup date is overdue ***
  bool isFollowupOverdue(String? followupDate) {
    if (followupDate == null || followupDate.isEmpty || followupDate == 'Not set') return false;
    
    try {
      final parsed = _parseFollowupDate(followupDate);
      if (parsed == null) return false;
      
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final followupDay = DateTime(parsed.year, parsed.month, parsed.day);
      
      return followupDay.isBefore(today);
    } catch (e) {
      return false;
    }
  }

  /// *** NEW: Check if followup date is today ***
  bool isFollowupToday(String? followupDate) {
    if (followupDate == null || followupDate.isEmpty || followupDate == 'Not set') return false;
    
    try {
      final parsed = _parseFollowupDate(followupDate);
      if (parsed == null) return false;
      
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final followupDay = DateTime(parsed.year, parsed.month, parsed.day);
      
      return followupDay.isAtSameMomentAs(today);
    } catch (e) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getOutstandings({String? customerRef}) async {
    await loadSession();
    final String? url = dotenv.env['OUTSTANDING_LIST_URL'];
    
    if (url == null || !hasValidSession) {
      return [];
    }

    try {
      final headers = await getHeaders(extraHeaders: {
        if (customerRef != null) 'customer_ref': customerRef,
      });

      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['message'] ?? []);
      }
    } catch (e) {
      debugPrint('Error getOutstandings: $e');
    }
    return [];
  }

  Future<Map<String, dynamic>> addCall(Map<String, dynamic> payload) async {
    await loadSession();
    final String? url = dotenv.env['CALL_ENTRY_URL'];
    
    if (url == null || !hasValidSession) {
      return {
        'success': false, 
        'message': 'Configuration error or invalid session',
        'type': 'session_error'
      };
    }

    try {
      if (payload.containsKey('client_id') && payload['client_id'] != null) {
        final clientId = payload['client_id'];
        if (clientId is int && clientId > 0) {
          final client = await getClientLovById(clientId);
          if (client != null) {
            payload['client_name'] = client['Client_name'] ?? client['client_name'];
          }
        }
      }

      final headers = await getHeaders();
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200 || response.statusCode == 201) {
        _clearCallCache();
        
        try {
          final responseData = jsonDecode(response.body);
          return {
            'success': true,
            'message': responseData['message'] ?? 'Call added successfully',
            'data': responseData
          };
        } catch (e) {
          return {
            'success': true,
            'message': 'Call added successfully'
          };
        }
      } else {
        return _handleHttpError(response, 'Add call');
      }
    } catch (e) {
      debugPrint('❌ Error addCall: $e');
      if (e.toString().contains('timeout')) {
        return {
          'success': false,
          'message': 'Request timeout. Please check your connection and try again.',
          'type': 'timeout_error'
        };
      }
      return {
        'success': false,
        'message': 'Failed to add call. Please try again.',
        'type': 'network_error'
      };
    }
  }

  /// *** UPDATED createClient METHOD with 100% API-based phone code support ***
  Future<Map<String, dynamic>> createClient(Map<String, dynamic> payload) async {
    await loadSession();
    final String? url = dotenv.env['CLIENT_CREATE_URL'];

    if (url == null) {
      return {'success': false, 'message': 'CLIENT_CREATE_URL not found in environment'};
    }

    if (!hasValidSession) {
      return {'success': false, 'message': 'Invalid session. Please login again.'};
    }

    try {
      final clientName = payload['Client_Name']?.toString() ?? '';
      if (clientName.isNotEmpty) {
        final exists = await checkClientExistsInLov(clientName);
        if (exists) {
          return {
            'success': false, 
            'message': 'Client "$clientName" already exists in the system.',
            'type': 'duplicate'
          };
        }
      }

      payload['Record_Status'] = 'PENDING';
      
      debugPrint('=== CREATECLIENT WITH 100% API-BASED PHONE CODE DETECTION ===');
      
      // *** UPDATED: 100% API-based country/phone code handling ***
      if (payload.containsKey('Country') && payload['Country'] != null) {
        final countryValue = payload['Country'].toString();
        debugPrint('🌍 Country in payload: $countryValue');
        
        if (RegExp(r'^\d+$').hasMatch(countryValue)) {
          debugPrint('✅ Country value is already a phone code: $countryValue');
        } else {
          final phoneCode = await getPhoneCodeForCountry(countryValue);
          payload['Country'] = phoneCode;
          debugPrint('🔄 API converted country name "$countryValue" to phone code: $phoneCode');
        }
      } else {
        debugPrint('🔄 No country in payload, using 100% API-based detection...');
        final detectionResult = await getDefaultCountryAndPhoneCodeForClient();
        if (detectionResult != null) {
          final phoneCode = detectionResult['phoneCode']!;
          payload['Country'] = phoneCode;
          debugPrint('🎯 API detected country: ${detectionResult['country']} → phone code: $phoneCode');
        }
      }
      
      final criticalFields = [
        'Record_Status', 
        'Client_Name', 
        'Contact_Person', 
        'Area', 
        'Country', 
        'Email', 
        'Mobile', 
        'Phone',
        'Sales_Person_id'
      ];
      
      final Map<String, dynamic> cleanPayload = {};
      
      payload.forEach((key, value) {
        if (criticalFields.contains(key)) {
          cleanPayload[key] = value;
        } else if (value != null) {
          if (value is String && value.trim().isNotEmpty) {
            cleanPayload[key] = value;
          } else if (value is int && value != 0) {
            cleanPayload[key] = value;
          } else if (value is bool) {
            cleanPayload[key] = value;
          }
        }
      });

      cleanPayload['Record_Status'] = 'PENDING';
      
      if (employeeRefId != null && employeeRefId!.isNotEmpty) {
        final salesPersonId = int.tryParse(employeeRefId!) ?? 0;
        if (salesPersonId > 0) {
          cleanPayload['Sales_Person_id'] = salesPersonId;
        }
      }

      debugPrint('=== FINAL PAYLOAD (100% API-BASED PHONE CODE) ===');
      debugPrint('Country (API Phone Code): ${cleanPayload["Country"]}');
      debugPrint('Complete payload: $cleanPayload');

      final headers = await getHeaders();
      final response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(cleanPayload),
      ).timeout(const Duration(seconds: 30));

      if (response.body.isEmpty) {
        return {'success': false, 'message': 'Empty response from server'};
      }

      if (response.body.contains('ORA-01400') || response.body.contains('cannot insert NULL')) {
        return {'success': false, 'message': 'Session expired or required field missing. Please login again.', 'type': 'session_error'};
      }

      try {
        final responseData = jsonDecode(response.body);
        
        if (response.statusCode == 200 || response.statusCode == 201) {
          if (responseData is Map<String, dynamic>) {
            String message = responseData['message']?.toString() ?? '';
            
            if (message.toLowerCase().contains('created successfully') ||
                message.toLowerCase().contains('client created') ||
                message.toLowerCase().contains('success')) {
              
              _clearClientLovCache();
              
              return {
                'success': true, 
                'message': message, 
                'data': responseData,
                'sentRecordStatus': cleanPayload['Record_Status'],
                'sentCountryPhoneCode': cleanPayload['Country'],
                'apiDetected': true,
              };
            } 
            else if (message.toLowerCase().contains('already available') ||
                    message.toLowerCase().contains('already exists') ||
                    message.toLowerCase().contains('duplicate')) {
              return {'success': false, 'message': message, 'type': 'duplicate'};
            }
            else {
              return {'success': false, 'message': message.isNotEmpty ? message : 'Unknown response from server'};
            }
          }
          
          _clearClientLovCache();
          
          return {
            'success': true, 
            'message': 'Client created successfully',
            'sentRecordStatus': cleanPayload['Record_Status'],
            'sentCountryPhoneCode': cleanPayload['Country'],
            'apiDetected': true,
          };
        } else {
          return _handleHttpError(response, 'Create client');
        }
      } catch (jsonError) {
        debugPrint('❌ JSON PARSE ERROR: $jsonError');
        
        if (response.body.contains('ORA-') || response.body.contains('ERROR')) {
          return {'success': false, 'message': 'Database error: Please logout and login again.'};
        }
        return {'success': false, 'message': 'Invalid server response format.'};
      }
    } on http.ClientException catch (e) {
      return {'success': false, 'message': 'Network connection error. Please check your internet connection.'};
    } catch (e) {
      String errorMsg = e.toString().toLowerCase();
      if (errorMsg.contains('timeout')) {
        return {'success': false, 'message': 'Request timeout. Please check your connection and try again.'};
      }
      return {'success': false, 'message': 'An unexpected error occurred. Please try again.'};
    }
  }

  Future<bool> checkClientExists(String clientName) async {
    if (clientName.trim().isEmpty) return false;
    
    try {
      return await checkClientExistsInLov(clientName);
    } catch (e) {
      debugPrint('Error checking client exists: $e');
      return false;
    }
  }

  Future<bool> validateSession() async {
    await loadSession();
    return hasValidSession;
  }

  Future<List<Map<String, dynamic>>> getCallData({bool forceRefresh = false}) async {
    await loadSession();
    
    if (!hasValidSession) {
      return _generateMockCallData();
    }

    try {
      final now = DateTime.now();
      final weekStart = _getSundayWeekStart(now);
      return await getWeeklyCallData(weekStart, forceRefresh: forceRefresh);
    } catch (e) {
      debugPrint('Error getCallData: $e');
      return _generateMockCallData();
    }
  }

  Future<List<Map<String, dynamic>>> getWeeklyCallData(
    DateTime weekStart, {
    bool forceRefresh = false,
  }) async {
    try {
      await loadSession();
      
      if (!hasValidSession) {
        return _generateMockWeeklyData(weekStart);
      }

      final normalizedWeekStart = _getSundayWeekStart(weekStart);
      final weekEnd = normalizedWeekStart.add(const Duration(days: 6));
      
      final dailyCounts = await getCallCountsForDateRange(
        normalizedWeekStart,
        weekEnd,
        forceRefresh: forceRefresh,
      );

      final now = DateTime.now();
      final normalizedNow = DateTime(now.year, now.month, now.day);
      final weeklyData = List.generate(7, (index) {
        final date = normalizedWeekStart.add(Duration(days: index));
        final normalizedDate = DateTime(date.year, date.month, date.day);
        final isToday = normalizedDate.isAtSameMomentAs(normalizedNow);
        final dayOfWeek = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index];
        final callCount = dailyCounts[normalizedDate] ?? 0;
        
        return {
          'date': date.toIso8601String(),
          'day': dayOfWeek,
          'calls': callCount,
          'isToday': isToday,
          'isPastOrToday': normalizedDate.isBefore(normalizedNow.add(Duration(days: 1))),
          'normalizedDate': normalizedDate,
        };
      });

      return weeklyData;
    } catch (e) {
      debugPrint('❌ Error in getWeeklyCallData: $e');
      return _generateMockWeeklyData(weekStart);
    }
  }

  Future<Map<DateTime, int>> getDailyCallData(
    DateTime month, {
    bool forceRefresh = false,
  }) async {
    await loadSession();
    
    if (!hasValidSession) {
      return _generateMockDailyCallData(month);
    }

    try {
      final monthStart = DateTime(month.year, month.month, 1);
      final monthEnd = DateTime(month.year, month.month + 1, 0);
      
      final dailyCounts = await getCallCountsForDateRange(
        monthStart,
        monthEnd,
        forceRefresh: forceRefresh,
      );

      final filteredCounts = <DateTime, int>{};
      dailyCounts.forEach((date, count) {
        if (date.year == month.year && date.month == month.month) {
          filteredCounts[date] = count;
        }
      });

      return filteredCounts;
    } catch (e) {
      debugPrint('❌ Error in getDailyCallData: $e');
      return _generateMockDailyCallData(month);
    }
  }
 
  Future<List<Map<String, dynamic>>> getCallDetailsForDate(
    DateTime date, {
    bool forceRefresh = false,
  }) async {
    try {
      final calls = await getCallsForDate(date, forceRefresh: forceRefresh);
      
      final detailedCalls = calls.map((call) {
        return {
          ...call,
          'parsedDate': _parseCallDate(call['call_date'] ?? call['date'] ?? call['Date']),
          'displayDate': formatDateForDisplay(call['call_date']?.toString() ?? call['date']?.toString()),
          'clientName': call['client_name'] ?? call['Client'] ?? call['client'] ?? 'Unknown',
        };
      }).toList();
      
      detailedCalls.sort((a, b) {
        final timeA = a['call_time']?.toString() ?? a['time']?.toString() ?? '00:00';
        final timeB = b['call_time']?.toString() ?? b['time']?.toString() ?? '00:00';
        return timeA.compareTo(timeB);
      });

      return detailedCalls;
    } catch (e) {
      debugPrint('❌ Error in getCallDetailsForDate: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getCallAnalytics({bool forceRefresh = false}) async {
    try {
      final callData = await getCallData(forceRefresh: forceRefresh);
      
      int totalCalls = 0;
      int todayCalls = 0;
      String bestDay = 'N/A';
      int maxCalls = 0;
      
      for (var day in callData) {
        final calls = day['calls'] as int? ?? 0;
        totalCalls += calls;
        
        if ((day['isToday'] as bool? ?? false) == true) {
          todayCalls = calls;
        }
        
        if (calls > maxCalls) {
          maxCalls = calls;
          bestDay = day['day'] as String? ?? 'N/A';
        }
      }
      
      double averageCalls = totalCalls > 0 ? totalCalls / 7.0 : 0.0;
      
      final analytics = {
        'totalWeekly': totalCalls,
        'todayCalls': todayCalls,
        'averageDaily': averageCalls,
        'weeklyData': callData,
        'bestDay': bestDay,
        'maxDailyCalls': maxCalls,
        'performance': _getCallPerformance(todayCalls, averageCalls),
        'trend': _getCallTrend(callData),
      };

      return analytics;
    } catch (e) {
      debugPrint('❌ Error getCallAnalytics: $e');
      return {
        'totalWeekly': 0,
        'todayCalls': 0,
        'averageDaily': 0.0,
        'weeklyData': [],
        'bestDay': 'N/A',
        'maxDailyCalls': 0,
        'performance': 'Unknown',
        'trend': 'Unknown',
      };
    }
  }

  String _getCallPerformance(int todayCalls, double averageCalls) {
    if (averageCalls == 0) return 'Unknown';
    
    try {
      double ratio = todayCalls / averageCalls;
      
      if (ratio >= 1.5) return 'Excellent';
      if (ratio >= 1.2) return 'Very Good';
      if (ratio >= 1.0) return 'Good';
      if (ratio >= 0.8) return 'Average';
      if (ratio >= 0.5) return 'Below Average';
      return 'Poor';
    } catch (e) {
      return 'Unknown';
    }
  }

  String _getCallTrend(List<Map<String, dynamic>> callData) {
    if (callData.length < 4) return 'Unknown';
    
    try {
      final pastDays = callData.where((day) => day['isPastOrToday'] == true).toList();
      if (pastDays.length < 4) return 'Unknown';
      final midPoint = pastDays.length ~/ 2;
      final firstHalf = pastDays.sublist(0, midPoint);
      final secondHalf = pastDays.sublist(midPoint);
      
      final firstHalfSum = firstHalf.fold<int>(0, (sum, day) => sum + (day['calls'] as int));
      final secondHalfSum = secondHalf.fold<int>(0, (sum, day) => sum + (day['calls'] as int));
      final firstHalfAvg = firstHalf.isNotEmpty ? firstHalfSum / firstHalf.length : 0.0;
      final secondHalfAvg = secondHalf.isNotEmpty ? secondHalfSum / secondHalf.length : 0.0;
      
      if (secondHalfAvg > firstHalfAvg * 1.1) return 'Increasing';
      if (secondHalfAvg < firstHalfAvg * 0.9) return 'Decreasing';
      return 'Stable';
    } catch (e) {
      debugPrint('Error calculating call trend: $e');
      return 'Unknown';
    }
  }

  /// *** ENHANCED: Dashboard summary with better followup integration ***
  Future<Map<String, dynamic>> getDashboardSummary({bool forceRefresh = false}) async {
    try {
      debugPrint('=== GENERATING DASHBOARD SUMMARY ===');
      
      final results = await Future.wait([
        getFollowupStats(forceRefresh: forceRefresh),
        getCallAnalytics(forceRefresh: forceRefresh),
      ]);

      final followupStats = results[0] as Map<String, dynamic>;
      final callAnalytics = results[1] as Map<String, dynamic>;

      final overdueCount = followupStats['overdue'] as int? ?? 0;
      final todayCount = followupStats['today'] as int? ?? 0;
      final totalCount = followupStats['total'] as int? ?? 0;
      final urgentCount = followupStats['urgentCount'] as int? ?? 0;
      final performance = callAnalytics['performance'] as String? ?? 'Unknown';
      final hasUrgent = urgentCount > 0;

      final summary = {
        'followups': followupStats,
        'calls': callAnalytics,
        'lastUpdated': DateTime.now().toIso8601String(),
        'userInfo': {
          'name': salesPersonName ?? 'Unknown',
          'company': companyName ?? 'Unknown',
          'branch': branchName ?? 'Unknown',
          'userId': userId ?? 'Unknown',
          'location': getUserLocationSummary(),
          'detectedCountry': _detectedCountryForCurrentBranch,
          'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
          'isDetectingCountry': _isDetectingCountry,
          'apiBasedDetection': true,
        },
        'status': {
          'hasUrgentFollowups': hasUrgent,
          'urgentFollowupCount': urgentCount,
          'callPerformance': performance,
          'totalActiveTasks': totalCount,
          'isOnline': true,
          'sessionValid': hasValidSession,
          'needsAttention': hasUrgent,
        },
        'notifications': _generateDashboardNotifications(followupStats, callAnalytics),
      };

      debugPrint('✅ Dashboard summary generated with ${totalCount} total tasks, ${urgentCount} urgent');
      return summary;
      
    } catch (e) {
      debugPrint('❌ Error in getDashboardSummary: $e');
      return {
        'followups': {'today': 0, 'overdue': 0, 'upcoming': 0, 'total': 0, 'urgentCount': 0},
        'calls': {'totalWeekly': 0, 'todayCalls': 0, 'averageDaily': 0.0},
        'lastUpdated': DateTime.now().toIso8601String(),
        'userInfo': {
          'name': salesPersonName ?? 'Unknown',
          'company': companyName ?? 'Unknown',
          'branch': branchName ?? 'Unknown',
          'userId': userId ?? 'Unknown',
          'location': getUserLocationSummary(),
          'detectedCountry': _detectedCountryForCurrentBranch,
          'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
          'isDetectingCountry': _isDetectingCountry,
          'apiBasedDetection': true,
        },
        'status': {
          'hasUrgentFollowups': false,
          'urgentFollowupCount': 0,
          'callPerformance': 'Unknown',
          'totalActiveTasks': 0,
          'isOnline': false,
          'sessionValid': hasValidSession,
          'needsAttention': false,
        },
        'notifications': [],
      };
    }
  }

  /// *** NEW: Generate dashboard notifications based on followup and call data ***
  List<Map<String, dynamic>> _generateDashboardNotifications(
    Map<String, dynamic> followupStats, 
    Map<String, dynamic> callAnalytics
  ) {
    final notifications = <Map<String, dynamic>>[];
    
    final overdueCount = followupStats['overdue'] as int? ?? 0;
    final todayCount = followupStats['today'] as int? ?? 0;
    final todayCalls = callAnalytics['todayCalls'] as int? ?? 0;
    final averageDaily = callAnalytics['averageDaily'] as double? ?? 0.0;
    
    // Overdue followups notification
    if (overdueCount > 0) {
      notifications.add({
        'id': 'overdue_followups',
        'type': 'urgent',
        'title': 'Overdue Follow-ups',
        'message': '$overdueCount follow-up${overdueCount > 1 ? 's are' : ' is'} overdue',
        'count': overdueCount,
        'action': 'view_followups',
        'color': 'red',
        'priority': 1,
      });
    }
    
    // Today's followups notification
    if (todayCount > 0) {
      notifications.add({
        'id': 'today_followups',
        'type': 'important',
        'title': 'Today\'s Follow-ups',
        'message': '$todayCount follow-up${todayCount > 1 ? 's' : ''} scheduled for today',
        'count': todayCount,
        'action': 'view_followups',
        'color': 'orange',
        'priority': 2,
      });
    }
    
    // Low call activity notification
    if (averageDaily > 0 && todayCalls < (averageDaily * 0.5)) {
      notifications.add({
        'id': 'low_call_activity',
        'type': 'info',
        'title': 'Call Activity',
        'message': 'Today\'s calls ($todayCalls) are below average (${averageDaily.toStringAsFixed(1)})',
        'count': todayCalls,
        'action': 'make_calls',
        'color': 'blue',
        'priority': 3,
      });
    }
    
    // Sort by priority
    notifications.sort((a, b) => (a['priority'] as int).compareTo(b['priority'] as int));
    
    return notifications;
  }

  /// *** NEW: Refresh followup data specifically ***
  Future<void> refreshFollowupData({bool force = true}) async {
    try {
      debugPrint('🔄 Refreshing followup data (force: $force)');
      if (force) _clearFollowupCache();
      await getFollowupData(forceRefresh: force);
      notifyListeners();
      debugPrint('✅ Followup data refreshed');
    } catch (e) {
      debugPrint('❌ Error refreshing follow-up data: $e');
    }
  }

  Future<void> refreshCallData({bool force = true}) async {
    try {
      if (force) _clearCallCache();
      await getCallData(forceRefresh: force);
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error refreshing call data: $e');
    }
  }

  Future<void> refreshClientLovData({bool force = true}) async {
    try {
      if (force) _clearClientLovCache();
      await getClientListLov(forceRefresh: force);
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error refreshing client LOV data: $e');
    }
  }

  Future<void> refreshCountryDetection({bool force = true}) async {
    try {
      if (force) clearCountryDetectionCache();
      
      if (branchName != null && branchName!.isNotEmpty) {
        await detectCountryAndPhoneCodeFromBranch(branchName);
      }
      
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error refreshing country + phone code detection: $e');
    }
  }

  Future<void> refreshDashboard({bool force = true}) async {
    try {
      if (force) {
        _clearCallCache();
        _clearClientLovCache();
        _clearFollowupCache();
        clearCountryDetectionCache();
      }
      
      await Future.wait([
        refreshFollowupData(force: force),
        refreshCallData(force: force),
        refreshClientLovData(force: force),
        refreshCountryDetection(force: force),
      ]);
      
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error refreshing dashboard: $e');
    }
  }

  /// *** UPDATED: Batch fetch with consistent date range ***
  Future<Map<String, List<Map<String, dynamic>>>> batchFetchDashboardData({
    bool forceRefresh = false,
    DateTime? specificWeek,
    DateTime? specificMonth,
  }) async {
    try {
      final stopwatch = Stopwatch()..start();
      
      final results = <String, List<Map<String, dynamic>>>{};
      final futures = <String, Future<List<Map<String, dynamic>>>>{
        'weeklyCallData': getWeeklyCallData(
          specificWeek ?? DateTime.now(),
          forceRefresh: forceRefresh,
        ),
        'followupData': getFollowupData(forceRefresh: forceRefresh),
        'todayFollowups': getTodayFollowups(forceRefresh: forceRefresh),
        'overdueFollowups': getOverdueFollowups(forceRefresh: forceRefresh),
        'upcomingFollowups': getUpcomingFollowups(forceRefresh: forceRefresh),
        'clientLovData': getClientListLov(forceRefresh: forceRefresh),
      };
      
      if (specificMonth != null) {
        final monthlyData = await getDailyCallData(specificMonth, forceRefresh: forceRefresh);
        results['monthlyCallData'] = monthlyData.entries.map((entry) => {
          'date': entry.key.toIso8601String(),
          'calls': entry.value,
        }).toList();
      }
      
      final batchResults = await Future.wait(futures.values);
      final keys = futures.keys.toList();
      
      for (int i = 0; i < keys.length; i++) {
        results[keys[i]] = batchResults[i];
      }
      
      stopwatch.stop();
      
      debugPrint('✅ Batch fetch completed in ${stopwatch.elapsedMilliseconds}ms');
      
      return results;
      
    } catch (e) {
      debugPrint('❌ Error in batch dashboard data fetch: $e');
      return {};
    }
  }

  Future<void> smartRefresh({
    bool forceAll = false,
    List<String>? specificSections,
  }) async {
    try {
      if (forceAll || specificSections == null) {
        await refreshDashboard(force: true);
        return;
      }
      
      final refreshTasks = <Future<void>>[];
      
      if (specificSections.contains('calls')) {
        refreshTasks.add(refreshCallData(force: true));
      }
      
      if (specificSections.contains('followups')) {
        refreshTasks.add(refreshFollowupData(force: true));
      }
      
      if (specificSections.contains('clients')) {
        refreshTasks.add(refreshClientLovData(force: true));
      }
      
      if (specificSections.contains('country')) {
        refreshTasks.add(refreshCountryDetection(force: true));
      }
      
      if (refreshTasks.isNotEmpty) {
        await Future.wait(refreshTasks);
        notifyListeners();
      }
      
    } catch (e) {
      debugPrint('❌ Error in smart refresh: $e');
    }
  }

  String formatDateForDisplay(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'N/A';
    
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
  }

  String formatTimeForDisplay(String? timeString) {
    if (timeString == null || timeString.isEmpty) return 'N/A';
    
    try {
      final parts = timeString.split(':');
      if (parts.length >= 2) {
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        
        final period = hour >= 12 ? 'PM' : 'AM';
        final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
        return '${displayHour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
      }
      return timeString;
    } catch (e) {
      return timeString;
    }
  }

  int getDaysUntilDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 0;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDay = DateTime(date.year, date.month, date.day);
      
      return targetDay.difference(today).inDays;
    } catch (e) {
      return 0;
    }
  }

  bool isDateToday(String? dateString) {
    if (dateString == null || dateString.isEmpty) return false;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      return date.year == now.year && 
             date.month == now.month && 
             date.day == now.day;
    } catch (e) {
      return false;
    }
  }

  bool isDateOverdue(String? dateString) {
    if (dateString == null || dateString.isEmpty) return false;
    
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final targetDay = DateTime(date.year, date.month, date.day);
      
      return targetDay.isBefore(today);
    } catch (e) {
      return false;
    }
  }

  String getUrgencyLevel(String? dateString, String? priority) {
    if (dateString == null || dateString.isEmpty) return 'unknown';
    
    try {
      final daysUntil = getDaysUntilDate(dateString);
      final priorityLevel = priority?.toLowerCase() ?? 'medium';
      
      if (daysUntil < 0) return 'overdue';
      if (daysUntil == 0) return 'due_today';
      if (daysUntil <= 1 && priorityLevel == 'high') return 'urgent';
      if (daysUntil <= 3 && priorityLevel == 'high') return 'high';
      if (daysUntil <= 7) return 'medium';
      return 'low';
    } catch (e) {
      return 'unknown';
    }
  }

  List<Map<String, dynamic>> _generateMockCallData() {
    final now = DateTime.now();
    final weekStart = _getSundayWeekStart(now);
    
    return List.generate(7, (index) {
      final date = weekStart.add(Duration(days: index));
      final normalizedNow = DateTime(now.year, now.month, now.day);
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final isToday = normalizedDate.isAtSameMomentAs(normalizedNow);
      final dayOfWeek = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index];
      
      int callCount;
      if (index == 0 || index == 6) { 
        callCount = isToday ? 3 : (2 + (now.millisecond % 3));
      } else { 
        callCount = isToday ? 12 : (8 + (index * 2) + (now.millisecond % 5));
      }
      
      return {
        'date': date.toIso8601String(),
        'day': dayOfWeek,
        'calls': callCount,
        'isToday': isToday,
      };
    });
  }

  List<Map<String, dynamic>> _generateMockWeeklyData(DateTime weekStart) {
    final now = DateTime.now();
    final normalizedWeekStart = _getSundayWeekStart(weekStart);
    final normalizedNow = DateTime(now.year, now.month, now.day);
    
    return List.generate(7, (index) {
      final date = normalizedWeekStart.add(Duration(days: index));
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final isToday = normalizedDate.isAtSameMomentAs(normalizedNow);
      final dayOfWeek = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][index];
      
      int callCount = 0;
      if (normalizedDate.isBefore(normalizedNow.add(Duration(days: 1)))) {
        if (index == 0 || index == 6) { 
          callCount = isToday ? 3 : (1 + (date.day % 3));
        } else { 
          callCount = isToday ? 12 : (8 + (index * 2) + (date.day % 5));
        }
      }
      
      return {
        'date': date.toIso8601String(),
        'day': dayOfWeek,
        'calls': callCount,
        'isToday': isToday,
        'isPastOrToday': normalizedDate.isBefore(normalizedNow.add(Duration(days: 1))),
      };
    });
  }

  Map<DateTime, int> _generateMockDailyCallData(DateTime month) {
    final Map<DateTime, int> data = {};
    final now = DateTime.now();
    final normalizedNow = DateTime(now.year, now.month, now.day);
    
    for (int day = 1; day <= DateTime(month.year, month.month + 1, 0).day; day++) {
      final date = DateTime(month.year, month.month, day);
      final normalizedDate = DateTime(date.year, date.month, date.day);
      
      if (normalizedDate.isBefore(normalizedNow.add(Duration(days: 1)))) {
        int callCount = 0;
        final sundayWeekdayIndex = _getSundayWeekdayIndex(normalizedDate);
        
        if (sundayWeekdayIndex >= 1 && sundayWeekdayIndex <= 5) { 
          callCount = 5 + (day % 10) + ((date.hashCode % 8).abs());
        } else { 
          callCount = (day % 4) + ((date.hashCode % 3).abs());
        }
        
        callCount = callCount.clamp(0, 20);
        
        if (callCount > 0) {
          data[normalizedDate] = callCount;
        }
      }
    }
    
    return data;
  }

  void clearCache() {
    _clearCallCache();
    _clearClientLovCache();
    _clearFollowupCache();
    clearCountryDetectionCache();
    notifyListeners();
    debugPrint('✅ All caches cleared');
  }

  /// *** FIXED: getCacheInfo method with corrected access to cache variables ***
  Map<String, dynamic> getCacheInfo() {
    return {
      'callDataCache': {
        'entries': _callDataCache.length,
        'keys': _callDataCache.keys.toList(),
        'lastFetch': _lastCallDataFetch?.toIso8601String() ?? 'Never',
        'memoryUsage': _calculateCacheMemoryUsage(),
      },
      'clientLovCache': {
        'entries': _clientLovCache?.length ?? 0,
        'lastFetch': _lastClientLovFetch?.toIso8601String() ?? 'Never',
        'isValid': _isClientLovCacheValid(),
      },
      'followupDataCache': {
        'entries': _followupDataCache?.length ?? 0,
        'lastFetch': _lastFollowupDataFetch?.toIso8601String() ?? 'Never',
        'isValid': _isFollowupCacheValid(),
      },
      'countryDetectionCache': {
        'entries': _branchCountryCache.length,
        'detectedCountry': _detectedCountryForCurrentBranch,
        'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
        'isDetecting': _isDetectingCountry,
        'cacheKeys': _branchCountryCache.keys.toList(),
        'phoneCodeCache': _countryToPhoneCodeCache.length,
        'apiBasedDetection': true,
      },
      'sessionInfo': {
        'valid': hasValidSession,
        'userId': userId ?? 'None',
        'employeeRefId': employeeRefId ?? 'None',
        'companyRef': companyRef ?? 'None',
        'branchName': branchName ?? 'None',
        'branchCountry': branchCountry ?? 'None',
        'userCountry': userCountry ?? 'None',
        'empCountry': empCountry ?? 'None',
      },
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

  int _calculateCacheMemoryUsage() {
    try {
      int totalEntries = 0;
      _callDataCache.forEach((key, value) {
        totalEntries += value.length;
      });
      return totalEntries;
    } catch (e) {
      return 0;
    }
  }

  Future<bool> checkNetworkConnectivity() async {
    try {
      final response = await http.get(
        Uri.parse('https://httpbin.org/status/200'),
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Network connectivity check failed: $e');
      return false;
    }
  }

  Map<String, dynamic> getPerformanceInsights() {
    return {
      'salesPersonName': salesPersonName ?? 'Unknown',
      'companyName': companyName ?? 'Unknown',
      'branchName': branchName ?? 'Unknown',
      'sessionActive': hasValidSession,
      'lastActivity': DateTime.now().toIso8601String(),
      'appVersion': '1.0.0',
      'cacheStatus': {
        'callDataCached': _callDataCache.isNotEmpty,
        'clientLovCached': _clientLovCache != null && _clientLovCache!.isNotEmpty,
        'followupDataCached': _followupDataCache != null && _followupDataCache!.isNotEmpty,
        'countryDetectionCached': _branchCountryCache.isNotEmpty,
        'phoneCodeDetectionCached': _countryToPhoneCodeCache.isNotEmpty,
        'lastCallFetch': _lastCallDataFetch?.toIso8601String() ?? 'Never',
        'lastClientLovFetch': _lastClientLovFetch?.toIso8601String() ?? 'Never',
        'lastFollowupFetch': _lastFollowupDataFetch?.toIso8601String() ?? 'Never',
        'cacheKeys': _callDataCache.keys.length,
        'clientLovCount': _clientLovCache?.length ?? 0,
        'followupCount': _followupDataCache?.length ?? 0,
        'countryDetectionCount': _branchCountryCache.length,
        'phoneCodeCacheCount': _countryToPhoneCodeCache.length,
        'detectedCountry': _detectedCountryForCurrentBranch,
        'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
        'isDetecting': _isDetectingCountry,
      },
      'locationInfo': {
        'branchCountry': branchCountry,
        'userCountry': userCountry,
        'empCountry': empCountry,
        'branchCity': branchCity,
        'branchState': branchState,
        'detectedCountry': _detectedCountryForCurrentBranch,
        'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
        'locationSummary': getUserLocationSummary(),
        'apiBasedDetection': true,
      },
    };
  }

  Map<String, String> getAppInfo() {
    return {
      'version': '1.0.0',
      'build': '1',
      'environment': 'production',
      'lastUpdated': DateTime.now().toIso8601String(),
      'platform': 'Flutter Web/Mobile',
      'features': '100% API-Based Country Detection, Phone Code API Integration, Client LOV Cache, Call Analytics, Enhanced Followup Management',
    };
  }

  Future<Map<String, dynamic>> getSyncStatus() async {
    try {
      final isConnected = await checkNetworkConnectivity();
      
      return {
        'isOnline': isConnected,
        'lastSync': DateTime.now().toIso8601String(),
        'sessionValid': hasValidSession,
        'dataLoaded': true,
        'syncInProgress': false,
        'cacheInfo': {
          'callDataCached': _callDataCache.isNotEmpty,
          'clientLovCached': _clientLovCache != null && _clientLovCache!.isNotEmpty,
          'followupDataCached': _followupDataCache != null && _followupDataCache!.isNotEmpty,
          'countryDetectionCached': _branchCountryCache.isNotEmpty,
          'phoneCodeDetectionCached': _countryToPhoneCodeCache.isNotEmpty,
          'cacheEntries': _callDataCache.length,
          'clientLovEntries': _clientLovCache?.length ?? 0,
          'followupEntries': _followupDataCache?.length ?? 0,
          'countryDetectionEntries': _branchCountryCache.length,
          'phoneCodeCacheEntries': _countryToPhoneCodeCache.length,
          'lastCallFetch': _lastCallDataFetch?.toIso8601String() ?? 'Never',
          'lastClientLovFetch': _lastClientLovFetch?.toIso8601String() ?? 'Never',
          'lastFollowupFetch': _lastFollowupDataFetch?.toIso8601String() ?? 'Never',
          'detectedCountry': _detectedCountryForCurrentBranch,
          'detectedPhoneCode': _detectedPhoneCodeForCurrentBranch,
          'isDetectingCountry': _isDetectingCountry,
          'apiBasedDetection': true,
        },
      };
    } catch (e) {
      debugPrint('Error getting sync status: $e');
      return {
        'isOnline': false,
        'lastSync': 'Never',
        'sessionValid': false,
        'dataLoaded': false,
        'syncInProgress': false,
        'cacheInfo': {
          'callDataCached': false,
          'clientLovCached': false,
          'followupDataCached': false,
          'countryDetectionCached': false,
          'phoneCodeDetectionCached': false,
          'cacheEntries': 0,
          'clientLovEntries': 0,
          'followupEntries': 0,
          'countryDetectionEntries': 0,
          'phoneCodeCacheEntries': 0,
          'lastCallFetch': 'Never',
          'lastClientLovFetch': 'Never',
          'lastFollowupFetch': 'Never',
          'detectedCountry': null,
          'detectedPhoneCode': null,
          'isDetectingCountry': false,
          'apiBasedDetection': true,
        },
      };
    }
  }

  @override
  void dispose() {
    debugPrint('🗑️  DataService disposed');
    _clearCallCache();
    _clearClientLovCache();
    _clearFollowupCache();
    clearCountryDetectionCache();
    super.dispose();
  }
}

/// *** UPDATED: Extensions for DataService with enhanced followup support ***
extension DataServiceExtensions on DataService {
  Future<String> getCurrentWeekSummary() async {
    try {
      final weekData = await getCallData();
      final totalCalls = weekData.fold<int>(0, (sum, day) => sum + (day['calls'] as int));
      final todayCalls = weekData.firstWhere(
        (day) => day['isToday'] == true,
        orElse: () => {'calls': 0},
      )['calls'] as int;
      
      return 'Week: $totalCalls calls | Today: $todayCalls calls';
    } catch (e) {
      return 'Unable to load week summary';
    }
  }

  Future<int> getUrgentFollowupsCount() async {
    try {
      final stats = await getFollowupStats();
      return (stats['today'] as int) + (stats['overdue'] as int);
    } catch (e) {
      return 0;
    }
  }

  Future<bool> hasActivityToday() async {
    try {
      final results = await Future.wait([
        getCallCountForDate(DateTime.now()),
        getTodayFollowups(),
      ]);
      
      return (results[0] as int) > 0 || (results[1] as List).isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// *** NEW: Get followup reminder summary ***
  Future<String> getFollowupReminderSummary() async {
    try {
      final stats = await getFollowupStats();
      final overdue = stats['overdue'] as int? ?? 0;
      final today = stats['today'] as int? ?? 0;
      
      if (overdue > 0 && today > 0) {
        return '$overdue overdue, $today due today';
      } else if (overdue > 0) {
        return '$overdue overdue follow-up${overdue > 1 ? 's' : ''}';
      } else if (today > 0) {
        return '$today due today';
      } else {
        return 'All caught up!';
      }
    } catch (e) {
      return 'Unable to load followup summary';
    }
  }

  /// *** NEW: Get next followup due ***
  Future<Map<String, dynamic>?> getNextFollowupDue() async {
    try {
      final upcoming = await getUpcomingFollowups(days: 30);
      if (upcoming.isNotEmpty) {
        final next = upcoming.first;
        return {
          'client': next['clientName'],
          'date': next['originalDate'],
          'activity': next['activity'],
          'daysUntil': getDaysUntilDate(next['date']),
        };
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// *** NEW: Check if there are urgent followups requiring immediate attention ***
  Future<bool> hasUrgentFollowups() async {
    try {
      final stats = await getFollowupStats();
      final urgentCount = stats['urgentCount'] as int? ?? 0;
      return urgentCount > 0;
    } catch (e) {
      return false;
    }
  }

  String getUserLocationSummary() {
    final parts = <String>[];
    
    // Use detected country if available and no explicit country is set
    String? effectiveCountry = branchCountry ?? 
                              userCountry ?? 
                              empCountry ?? 
                              detectedBranchCountry;
    
    final branchNameLocal = branchName; 
    final branchCityLocal = branchCity; 
    final branchStateLocal = branchState;
    
    if (branchCityLocal != null && branchCityLocal.isNotEmpty) parts.add(branchCityLocal);
    if (branchStateLocal != null && branchStateLocal.isNotEmpty) parts.add(branchStateLocal);
    if (effectiveCountry != null && effectiveCountry.isNotEmpty) parts.add(effectiveCountry);
    
    String summary = parts.isNotEmpty ? parts.join(', ') : (branchNameLocal ?? 'Unknown Location');
    
    // Add API detection indicator with phone code
    if (detectedBranchCountry != null && 
        (branchCountry == null || branchCountry!.isEmpty) &&
        (userCountry == null || userCountry!.isEmpty) &&
        (empCountry == null || empCountry!.isEmpty)) {
      if (detectedBranchPhoneCode != null) {
        summary += ' (API: +$detectedBranchPhoneCode)';
      } else {
        summary += ' (API Detected)';
      }
    }
    
    return summary;
  }
  
  bool isUserInCountry(String countryName) {
    final effectiveCountry = branchCountry ?? 
                           userCountry ?? 
                           empCountry ?? 
                           detectedBranchCountry;
                           
    return effectiveCountry?.toLowerCase() == countryName.toLowerCase();
  }

  String? getEffectiveCountry() {
    return branchCountry ?? 
           userCountry ?? 
           empCountry ?? 
           detectedBranchCountry;
  }

  String? getEffectivePhoneCode() {
    final effectiveCountry = getEffectiveCountry();
    if (effectiveCountry != null) {
      final phoneCodeCache = countryToPhoneCodeCache;
      if (phoneCodeCache.containsKey(effectiveCountry)) {
        return phoneCodeCache[effectiveCountry];
      }
      if (effectiveCountry == detectedBranchCountry && detectedBranchPhoneCode != null) {
        return detectedBranchPhoneCode;
      }
      return getCountryCodeFromName(effectiveCountry);
    }
    return null;
  }

  bool isCountrySmartDetected() {
    return detectedBranchCountry != null &&
           (branchCountry == null || branchCountry!.isEmpty) &&
           (userCountry == null || userCountry!.isEmpty) &&
           (empCountry == null || empCountry!.isEmpty);
  }

  bool isPhoneCodeApiDetected() {
    return detectedBranchPhoneCode != null && isCountrySmartDetected();
  }

  Map<String, dynamic> getCountryDetectionStatus() {
    return {
      'explicit': {
        'branchCountry': branchCountry,
        'userCountry': userCountry,
        'empCountry': empCountry,
      },
      'detected': {
        'country': detectedBranchCountry,
        'phoneCode': detectedBranchPhoneCode,
        'isDetecting': isDetectingCountry,
        'countryCacheSize': branchCountryCacheSize,
        'phoneCodeCacheSize': phoneCodeCacheSize,
        'method': '100% API-Based Detection',
      },
      'effective': {
        'country': getEffectiveCountry(),
        'phoneCode': getEffectivePhoneCode(),
        'source': _getCountrySource(),
        'phoneCodeSource': _getPhoneCodeSource(),
        'isSmartDetected': isCountrySmartDetected(),
        'isPhoneCodeApiDetected': isPhoneCodeApiDetected(),
        'isApiBasedDetection': true,
      },
    };
  }

  String _getCountrySource() {
    if (branchCountry != null && branchCountry!.isNotEmpty) return 'Branch (Explicit)';
    if (userCountry != null && userCountry!.isNotEmpty) return 'User (Explicit)';
    if (empCountry != null && empCountry!.isNotEmpty) return 'Employee (Explicit)';
    if (detectedBranchCountry != null) return '100% API Detection';
    return 'Unknown';
  }

  String _getPhoneCodeSource() {
    if (isPhoneCodeApiDetected()) return 'REST Countries API';
    if (detectedBranchPhoneCode != null) return 'API + Minimal Fallback';
    return 'Minimal Fallback Mapping';
  }

  /// *** UPDATED: Force 100% API-based country + phone code detection refresh ***
  Future<bool> forceCountryDetection() async {
    try {
      final branchNameLocal = branchName; 
      if (branchNameLocal == null || branchNameLocal.isEmpty) {
        debugPrint('⚠️  No branch name available for 100% API-based country + phone code detection');
        return false;
      }

      clearCountryDetectionCache();
      final detectionResult = await detectCountryAndPhoneCodeFromBranch(branchNameLocal);
      
      return detectionResult != null;
    } catch (e) {
      debugPrint('❌ Error in forceCountryDetection: $e');
      return false;
    }
  }

  String getEffectiveCountryCode() {
    final effectivePhoneCode = getEffectivePhoneCode();
    if (effectivePhoneCode != null) {
      return effectivePhoneCode;
    }
    return '91'; // Default to India
  }

  /// *** UPDATED: Validate country setup with 100% API-based detection ***
  Map<String, dynamic> validateCountrySetup() {
    final effectiveCountry = getEffectiveCountry();
    final effectivePhoneCode = getEffectivePhoneCode();
    final hasExplicitCountry = (branchCountry != null && branchCountry!.isNotEmpty) ||
                              (userCountry != null && userCountry!.isNotEmpty) ||
                              (empCountry != null && empCountry!.isNotEmpty);
    
    return {
      'isValid': effectiveCountry != null,
      'effectiveCountry': effectiveCountry,
      'effectivePhoneCode': effectivePhoneCode,
      'hasExplicitCountry': hasExplicitCountry,
      'usesSmartDetection': !hasExplicitCountry && detectedBranchCountry != null,
      'usesApiPhoneCode': isPhoneCodeApiDetected(),
      'needsDetection': !hasExplicitCountry && detectedBranchCountry == null && branchName != null,
      'isDetecting': isDetectingCountry,
      'countryCode': effectivePhoneCode,
      'phoneCodeSource': _getPhoneCodeSource(),
      'detectionMethod': '100% API-Based (NO Hardcoded Cities)',
      'recommendations': _getCountrySetupRecommendations(effectiveCountry, effectivePhoneCode, hasExplicitCountry),
    };
  }

  List<String> _getCountrySetupRecommendations(String? effectiveCountry, String? effectivePhoneCode, bool hasExplicitCountry) {
    final recommendations = <String>[];
    final branchNameLocal = branchName; 
    
    if (effectiveCountry == null) {
      recommendations.add('No country information available - this may cause issues with phone number formatting');
      
      if (branchNameLocal != null && branchNameLocal.isNotEmpty) {
        recommendations.add('Try running 100% API-based country + phone code detection for branch: $branchNameLocal');
        recommendations.add('Detection uses: Nominatim OpenStreetMap → REST Countries → Alternative APIs');
      } else {
        recommendations.add('Branch name is missing - API-based detection not possible');
      }
    } else if (!hasExplicitCountry && detectedBranchCountry != null) {
      if (isPhoneCodeApiDetected()) {
        recommendations.add('Currently using 100% API-detected country and phone code: $effectiveCountry (+$effectivePhoneCode)');
        recommendations.add('Detection method: Geocoding APIs + REST Countries API');
      } else {
        recommendations.add('Currently using API-detected country: $effectiveCountry (phone code from minimal fallback)');
        recommendations.add('Phone code could not be detected via REST Countries API');
      }
      recommendations.add('Consider adding explicit country information to user profile for better accuracy');
    } else if (hasExplicitCountry) {
      final phoneCodeCache = countryToPhoneCodeCache;
      if (phoneCodeCache.containsKey(effectiveCountry)) {
        recommendations.add('Using explicit country with API-detected phone code: $effectiveCountry (+$effectivePhoneCode)');
      } else {
        recommendations.add('Using explicit country with fallback phone code: $effectiveCountry (+$effectivePhoneCode)');
        recommendations.add('Consider running API detection to get accurate phone code');
      }
    }
    
    if (isDetectingCountry) {
      recommendations.add('100% API-based country + phone code detection is currently in progress...');
    }
    
    if (effectivePhoneCode == null) {
      recommendations.add('Unable to determine phone code - client creation may fail');
    }
    
    // Add API status info
    recommendations.add('Detection Status: NO hardcoded cities - uses only external APIs');
    
    return recommendations;
  }

  /// *** UPDATED: Get comprehensive location info with followup integration ***
  Map<String, dynamic> getComprehensiveLocationInfo() {
    return {
      'branch': {
        'name': branchName,
        'city': branchCity,
        'state': branchState,
        'country': branchCountry,
      },
      'user': {
        'country': userCountry,
      },
      'employee': {
        'country': empCountry,
      },
      'detection': {
        'detectedCountry': detectedBranchCountry,
        'detectedPhoneCode': detectedBranchPhoneCode,
        'isDetecting': isDetectingCountry,
        'countryCacheSize': branchCountryCacheSize,
        'phoneCodeCacheSize': phoneCodeCacheSize,
        'method': '100% API-Based Detection',
        'apis': [
          'Nominatim OpenStreetMap (Primary)',
          'REST Countries Capital Search',
          'Alternative Geocoding Services',
          'REST Countries Phone Code API'
        ],
        'noHardcodedCities': true,
      },
      'effective': {
        'country': getEffectiveCountry(),
        'phoneCode': getEffectivePhoneCode(),
        'countrySource': _getCountrySource(),
        'phoneCodeSource': _getPhoneCodeSource(),
        'summary': getUserLocationSummary(),
        'isSmartDetected': isCountrySmartDetected(),
        'isPhoneCodeApiDetected': isPhoneCodeApiDetected(),
        'isApiBasedDetection': true,
      },
      'validation': validateCountrySetup(),
    };
  }

  /// *** NEW: Get complete country and phone code info for client creation ***
  Future<Map<String, String>?> getCompleteCountryInfoForClient() async {
    return await getDefaultCountryAndPhoneCodeForClient();
  }

  /// *** NEW: Get phone code for any country (with 100% API support) ***
  Future<String> getPhoneCodeForAnyCountry(String countryName) async {
    return await getPhoneCodeForCountry(countryName);
  }

  /// *** NEW: Check if phone code cache is available ***
  bool hasPhoneCodeCache() {
    return phoneCodeCacheSize > 0;
  }

  /// *** NEW: Check if followup cache is available ***
  bool hasFollowupCache() {
    return _followupDataCache != null && _followupDataCache!.isNotEmpty;
  }

  /// *** NEW: Get followup cache statistics ***
  Map<String, dynamic> getFollowupCacheStats() {
    return {
      'totalEntries': _followupDataCache?.length ?? 0,
      'lastFetch': _lastFollowupDataFetch?.toIso8601String() ?? 'Never',
      'isValid': _isFollowupCacheValid(),
      'cacheEnabled': true,
      'cacheDuration': '5 minutes',
      'hasData': _followupDataCache != null && _followupDataCache!.isNotEmpty,
    };
  }

  /// *** UPDATED: Get phone code cache statistics with API info ***
  Map<String, dynamic> getPhoneCodeCacheStats() {
    final phoneCodeCache = countryToPhoneCodeCache;
    return {
      'totalEntries': phoneCodeCache.length,
      'countries': phoneCodeCache.keys.toList(),
      'phoneCodes': phoneCodeCache.values.toList(),
      'hasApiDetectedCodes': phoneCodeCache.isNotEmpty,
      'detectedPhoneCode': detectedBranchPhoneCode,
      'detectedCountry': detectedBranchCountry,
      'apiBasedDetection': true,
      'noHardcodedCities': true,
      'detectionMethod': '100% API-Based',
      'primaryApis': [
        'Nominatim OpenStreetMap',
        'REST Countries API'
      ],
    };
  }

  /// *** NEW: Get API detection statistics ***
  Map<String, dynamic> getApiDetectionStats() {
    return {
      'countriesDetected': branchCountryCacheSize,
      'phoneCodesDetected': phoneCodeCacheSize,
      'currentlyDetecting': isDetectingCountry,
      'lastDetectedCountry': detectedBranchCountry,
      'lastDetectedPhoneCode': detectedBranchPhoneCode,
      'apiMethods': {
        'geocoding': 'Nominatim OpenStreetMap',
        'capitalSearch': 'REST Countries Capital API',
        'phoneCodeLookup': 'REST Countries IDD API',
        'alternativeGeocoding': 'OpenCage/Mapbox (if configured)',
      },
      'fallbackStrategy': 'Minimal hardcoded mapping (7 countries only)',
      'zeroHardcodedCities': true,
      'successRate': _calculateApiSuccessRate(),
    };
  }

  double _calculateApiSuccessRate() {
    if (branchCountryCacheSize == 0) return 0.0;
    
    // If we have detected both country and phone code, it's a success
    int successfulDetections = 0;
    final countryCache = branchCountryCache;
    final phoneCodeCache = countryToPhoneCodeCache;
    
    for (String country in countryCache.values) {
      if (phoneCodeCache.containsKey(country)) {
        successfulDetections++;
      }
    }
    
    return (successfulDetections / branchCountryCacheSize) * 100;
  }

  /// *** NEW: Test API detection capability ***
  Future<Map<String, dynamic>> testApiDetection(String testCityName) async {
    if (testCityName.trim().isEmpty) {
      return {
        'success': false,
        'message': 'City name cannot be empty',
      };
    }

    debugPrint('🧪 Testing API detection for: $testCityName');
    
    try {
      final result = await detectCountryAndPhoneCodeFromBranch(testCityName);
      
      if (result != null) {
        return {
          'success': true,
          'testCity': testCityName,
          'detectedCountry': result['country'],
          'detectedPhoneCode': result['phoneCode'],
          'message': 'API detection successful',
          'apiMethod': '100% API-Based Detection',
          'noHardcodedCities': true,
        };
      } else {
        return {
          'success': false,
          'testCity': testCityName,
          'message': 'Could not detect country via any API method',
          'apiMethod': '100% API-Based Detection',
          'noHardcodedCities': true,
        };
      }
    } catch (e) {
      return {
        'success': false,
        'testCity': testCityName,
        'error': e.toString(),
        'message': 'API detection failed with error',
      };
    }
  }
}
