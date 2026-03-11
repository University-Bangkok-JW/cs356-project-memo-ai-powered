class Memo {
  final int? id;
  final int userId;
  final String contents;
  final String? createdAt;

  Memo({this.id, required this.userId, required this.contents, this.createdAt});

  /// Converts the memo instance into a map suitable for database persistence.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'contents': contents,
      'created_at': createdAt,
    };
  }
}
