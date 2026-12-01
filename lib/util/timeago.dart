/// Compact "3m / 5h / 2d / 26 Nov" timestamps for feeds and comments.
String timeAgo(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().toUtc().difference(dt.toUtc());
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = dt.month >= 1 && dt.month <= 12 ? months[dt.month - 1] : '';
  return '${dt.day} $month';
}
