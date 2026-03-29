import 'package:cloud_firestore/cloud_firestore.dart';

enum SessionStatus { pending, active, completed }

class Session {
  final String id;
  final String userId;
  final SessionStatus status;
  final int durationMinutes;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? message;
  final String shareToken;

  Session({
    required this.id,
    required this.userId,
    required this.status,
    required this.durationMinutes,
    required this.createdAt,
    required this.expiresAt,
    this.message,
    required this.shareToken,
  });

  factory Session.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Session(
      id: doc.id,
      userId: data['userId'] as String,
      status: _parseStatus(data['status'] as String),
      durationMinutes: data['durationMinutes'] as int,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      expiresAt: (data['expiresAt'] as Timestamp).toDate(),
      message: data['message'] as String?,
      shareToken: data['shareToken'] as String,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'userId': userId,
      'status': status.name,
      'durationMinutes': durationMinutes,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
      'message': message,
      'shareToken': shareToken,
    };
  }

  Session copyWith({
    String? id,
    String? userId,
    SessionStatus? status,
    int? durationMinutes,
    DateTime? createdAt,
    DateTime? expiresAt,
    String? message,
    String? shareToken,
  }) {
    return Session(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      status: status ?? this.status,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      message: message ?? this.message,
      shareToken: shareToken ?? this.shareToken,
    );
  }

  static SessionStatus _parseStatus(String status) {
    switch (status) {
      case 'pending':
        return SessionStatus.pending;
      case 'active':
        return SessionStatus.active;
      case 'completed':
        return SessionStatus.completed;
      default:
        return SessionStatus.pending;
    }
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Duration get remainingTime {
    final now = DateTime.now();
    if (now.isAfter(expiresAt)) return Duration.zero;
    return expiresAt.difference(now);
  }
}
