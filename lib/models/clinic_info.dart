class ClinicInfo {
  final String name;
  final String? address;
  final String? phone;
  final String? email;
  final String? website;
  final String? logoPath;

  ClinicInfo({
    required this.name,
    this.address,
    this.phone,
    this.email,
    this.website,
    this.logoPath,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'address': address,
      'phone': phone,
      'email': email,
      'website': website,
      'logoPath': logoPath,
    };
  }

  factory ClinicInfo.fromMap(Map<String, dynamic> map) {
    return ClinicInfo(
      name: map['name'],
      address: map['address'],
      phone: map['phone'],
      email: map['email'],
      website: map['website'],
      logoPath: map['logoPath'],
    );
  }
}
