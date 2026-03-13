class Memo {
  final int? id;
  final int userId;
  final String contents;
  final String? dateTarget; // Target date for the memo or schedule
  final String? createdAt;

  Memo({this.id, required this.userId, required this.contents, this.dateTarget, this.createdAt});

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'user_id': userId,
      'contents': contents,
      'date_target': dateTarget,
      'created_at': createdAt,
    };
  }
}
