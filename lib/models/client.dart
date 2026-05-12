class Client {
  final String id;
  final String name;
  final String address;
  final String ntn;
  final String phone;
  final String email;
  final String contactPerson;
  final DateTime createdAt;
  final String? hsCode; // Optional field

  Client({
    required this.id,
    required this.name,
    required this.address,
    required this.ntn,
    required this.phone,
    required this.email,
    required this.contactPerson,
    required this.createdAt,
    this.hsCode, // Optional in constructor
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'ntn': ntn,
      'phone': phone,
      'email': email,
      'contactPerson': contactPerson,
      'createdAt': createdAt.toIso8601String(),
      if (hsCode != null) 'hsCode': hsCode, // Only include if not null
    };
  }

  factory Client.fromMap(Map<String, dynamic> map) {
    return Client(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      address: map['address'] ?? '',
      ntn: map['ntn'] ?? '',
      phone: map['phone'] ?? '',
      email: map['email'] ?? '',
      contactPerson: map['contactPerson'] ?? '',
      createdAt: DateTime.parse(map['createdAt']),
      hsCode: map['hsCode'], // May be null
    );
  }

  Client copyWith({
    String? id,
    String? name,
    String? address,
    String? ntn,
    String? phone,
    String? email,
    String? contactPerson,
    DateTime? createdAt,
    String? hsCode,
  }) {
    return Client(
      id: id ?? this.id,
      name: name ?? this.name,
      address: address ?? this.address,
      ntn: ntn ?? this.ntn,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      contactPerson: contactPerson ?? this.contactPerson,
      createdAt: createdAt ?? this.createdAt,
      hsCode: hsCode ?? this.hsCode,
    );
  }
}
