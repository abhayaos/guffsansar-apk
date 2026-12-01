/// One row from `GET /api/notifications`.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.actorName,
    required this.confessionId,
    required this.communityName,
    required this.text,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id']?.toString() ?? '',
        type: json['type']?.toString() ?? 'system',
        actorName: json['actorName']?.toString() ?? '',
        confessionId: json['confessionId']?.toString() ?? '',
        communityName: json['communityName']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        read: json['read'] == true,
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      );

  final String id;
  final String type;
  final String actorName;
  final String confessionId;
  final String communityName;
  final String text;
  final bool read;
  final DateTime? createdAt;

  String get title => switch (type) {
    'comment' => 'New comment',
    'reply' => 'New reply',
    'like' => 'Someone liked your post',
    'join' => 'Community update',
    _ => 'Guff Sansar',
  };

  String get summary => text.trim().isNotEmpty
      ? text.trim()
      : actorName.trim().isNotEmpty
      ? '$actorName · $communityName'
      : communityName;
}

/// Response envelope for the notifications endpoint.
class NotificationPage {
  const NotificationPage({required this.items, required this.unreadCount});

  factory NotificationPage.fromJson(Map<String, dynamic> json) =>
      NotificationPage(
        items: json['notifications'] is List
            ? [
                for (final n in json['notifications'] as List)
                  AppNotification.fromJson(Map<String, dynamic>.from(n as Map)),
              ]
            : const <AppNotification>[],
        unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      );

  final List<AppNotification> items;
  final int unreadCount;
}
