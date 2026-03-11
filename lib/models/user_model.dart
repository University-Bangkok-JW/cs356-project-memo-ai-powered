class UserModel {
  final int? id;
  final String nameDisplay;
  final String pwdHash;
  final String email;
  final String? createdAt;
  final String? updatedAt;

  UserModel({this.id, required this.nameDisplay, required this.pwdHash, required this.email, this.createdAt, this.updatedAt});

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name_display': nameDisplay,
      'pwd_hash': pwdHash,
      'email': email,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}
