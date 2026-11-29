import 'package:cloud_firestore/cloud_firestore.dart';

/// Simple friend model representing a user the current user has added.
class Friend {
  final String uid;
  final String displayName;
  final String email;
  final String? photoUrl;

  const Friend({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
  });

  factory Friend.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Friend document is missing data');
    }
    return Friend(
      uid: doc.id,
      displayName: data['displayName'] as String? ?? 'Unnamed',
      email: data['email'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'email': email,
        if (photoUrl != null) 'photoUrl': photoUrl,
      };
}
