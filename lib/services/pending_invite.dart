/// In-memory holder for an invite token captured from a deep link before
/// login. Cleared once the invite is redeemed or dismissed. Never persisted
/// to disk (the raw token is sensitive and single-use).
class PendingInvite {
  PendingInvite._();

  static String? token;
}
