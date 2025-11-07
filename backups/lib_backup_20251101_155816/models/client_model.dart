// lib/models/client_model.dart

class Client {
  final int id;
  final String customerName;
  final String contactPerson;
  final String email;

  const Client({
    required this.id,
    required this.customerName,
    required this.contactPerson,
    required this.email,
  });

  // This factory constructor creates a Client from JSON.
  // UPDATE THESE KEYS TO MATCH YOUR API's JSON RESPONSE!
  factory Client.fromJson(Map<String, dynamic> json) {
    return Client(
      id: json['ClientID'], // Was 'id', now it's 'ClientID'
      customerName: json['CustomerName'], // Was 'companyName', now 'CustomerName'
      contactPerson: json['ContactPerson'], // Was 'name', now 'ContactPerson'
      email: json['EmailAddress'], // Was 'email', now 'EmailAddress'
    );
  }
}