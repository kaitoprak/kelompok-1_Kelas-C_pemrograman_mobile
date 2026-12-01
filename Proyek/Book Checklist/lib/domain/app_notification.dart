enum NotificationKind { push, follower, reminder, system }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.kind,
    required this.createdAt,
    this.isRead = false,
    this.route,
  });

  final String id;
  final String title;
  final String body;
  final NotificationKind kind;
  final DateTime createdAt;
  final bool isRead;
  final String? route;

  AppNotification copyWith({
    String? id,
    String? title,
    String? body,
    NotificationKind? kind,
    DateTime? createdAt,
    bool? isRead,
    String? route,
  }) => AppNotification(
    id: id ?? this.id,
    title: title ?? this.title,
    body: body ?? this.body,
    kind: kind ?? this.kind,
    createdAt: createdAt ?? this.createdAt,
    isRead: isRead ?? this.isRead,
    route: route ?? this.route,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'body': body,
    'kind': kind.name,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'isRead': isRead,
    if (route != null) 'route': route,
  };

  factory AppNotification.fromMap(Map<String, Object?> map) {
    final kindName = map['kind'] as String? ?? NotificationKind.system.name;
    final kind = NotificationKind.values.asNameMap()[kindName] ??
        NotificationKind.system;
    final createdAtMs = map['createdAt'];
    return AppNotification(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'MyShelf',
      body: map['body'] as String? ?? '',
      kind: kind,
      createdAt: createdAtMs is int
          ? DateTime.fromMillisecondsSinceEpoch(createdAtMs)
          : DateTime.now(),
      isRead: map['isRead'] as bool? ?? false,
      route: map['route'] as String?,
    );
  }
}
