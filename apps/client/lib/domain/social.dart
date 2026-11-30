class SocialPost {
  const SocialPost({
    required this.id,
    required this.author,
    required this.authorId,
    required this.caption,
    required this.kind,
    required this.visibility,
    required this.own,
    required this.liked,
    required this.likeCount,
    required this.commentCount,
    required this.following,
  });
  final String id;
  final String author;
  final String authorId;
  final String caption;
  final String kind;
  final String visibility;
  final bool own;
  final bool liked;
  final int likeCount;
  final int commentCount;
  final bool following;
}

class SocialFeedPage {
  const SocialFeedPage({required this.items, this.nextOffset});
  final List<SocialPost> items;
  final int? nextOffset;
}

class SocialComment {
  const SocialComment({
    required this.id,
    required this.author,
    required this.message,
    required this.own,
  });
  final String id;
  final String author;
  final String message;
  final bool own;
}

class SocialCommentPage {
  const SocialCommentPage({required this.items, this.nextOffset});
  final List<SocialComment> items;
  final int? nextOffset;
}

class SocialPreferences {
  const SocialPreferences({
    required this.displayName,
    required this.automatic,
  });
  final String displayName;
  final bool automatic;
}

class SocialFollowedAccount {
  const SocialFollowedAccount({required this.id, this.name});
  final String id;
  final String? name;
}

class ModerationReport {
  const ModerationReport({
    required this.activityId,
    required this.reporterId,
    required this.caption,
    required this.reason,
  });
  final String activityId;
  final String reporterId;
  final String caption;
  final String reason;
}

class SocialFailure implements Exception {
  const SocialFailure(this.message);
  final String message;
}

abstract interface class SocialRepository {
  Future<SocialFeedPage> loadFeed(int offset, {bool followingOnly = false});
  Future<SocialPreferences> loadPreferences();
  Future<List<String>> loadBlocks();
  Future<List<SocialFollowedAccount>> loadFollowing();
  Future<void> createPost(String postId, String caption, String visibility);
  Future<void> updatePreferences(String displayName, bool automatic);
  Future<void> toggleLike(String postId, bool active);
  Future<void> toggleFollow(String accountId, bool active);
  Future<void> toggleBlock(String accountId, bool active);
  Future<void> toggleVisibility(String postId, String visibility);
  Future<void> reportPost(String postId, String reason);
  Future<SocialCommentPage> loadComments(String postId, int offset);
  Future<void> addComment(String postId, String commentId, String message);
  Future<void> removeComment(String postId, String commentId);
  Future<List<ModerationReport>> loadModerationReports();
  Future<void> decideModerationReport(
    String activityId,
    String reporterId,
    String decision,
  );
}
