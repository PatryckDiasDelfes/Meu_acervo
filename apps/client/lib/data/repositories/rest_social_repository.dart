import '../../domain/library.dart';
import '../../domain/social.dart';
import '../datasources/social_remote_datasource.dart';

class RestSocialRepository implements SocialRepository {
  RestSocialRepository(this._dataSource);
  final SocialRemoteDataSource _dataSource;

  @override
  Future<SocialFeedPage> loadFeed(
    int offset, {
    bool followingOnly = false,
  }) async {
    try {
      final data = await _dataSource.loadFeed(offset, followingOnly: followingOnly);
      return SocialFeedPage(
        items: (data['items'] as List<dynamic>).map((item) {
          final p = item as Map<String, dynamic>;
          return SocialPost(
            id: p['id'] as String,
            author: p['author'] as String,
            authorId: p['authorId'] as String,
            caption: p['caption'] as String,
            kind: p['kind'] as String,
            visibility: p['visibility'] as String,
            own: p['own'] as bool,
            liked: p['liked'] == true,
            likeCount: (p['likeCount'] as num?)?.toInt() ?? 0,
            commentCount: (p['commentCount'] as num?)?.toInt() ?? 0,
            following: p['following'] == true,
          );
        }).toList(),
        nextOffset: data['nextOffset'] as int?,
      );
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<SocialPreferences> loadPreferences() async {
    try {
      final data = await _dataSource.loadPreferences();
      return SocialPreferences(
        displayName: data['displayName'] as String? ?? '',
        automatic: data['automatic'] == true,
      );
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<List<String>> loadBlocks() async {
    try {
      final data = await _dataSource.loadBlocks();
      return data.cast<String>();
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<List<SocialFollowedAccount>> loadFollowing() async {
    try {
      final data = await _dataSource.loadFollowing();
      return data.map((item) {
        final a = item as Map<String, dynamic>;
        return SocialFollowedAccount(
          id: a['id'] as String,
          name: a['name'] as String?,
        );
      }).toList();
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> createPost(
    String postId,
    String caption,
    String visibility,
  ) async {
    try {
      await _dataSource.savePost(postId, caption, visibility);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> updatePreferences(String displayName, bool automatic) async {
    try {
      await _dataSource.savePreferences(displayName, automatic);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> toggleLike(String postId, bool active) async {
    try {
      await _dataSource.toggleLike(postId, active);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> toggleFollow(String accountId, bool active) async {
    try {
      await _dataSource.toggleFollow(accountId, active);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> toggleBlock(String accountId, bool active) async {
    try {
      await _dataSource.toggleBlock(accountId, active);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> toggleVisibility(String postId, String visibility) async {
    try {
      await _dataSource.updateVisibility(postId, visibility);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> reportPost(String postId, String reason) async {
    try {
      await _dataSource.reportPost(postId, reason);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<SocialCommentPage> loadComments(String postId, int offset) async {
    try {
      final data = await _dataSource.loadComments(postId, offset);
      return SocialCommentPage(
        items: (data['items'] as List<dynamic>).map((item) {
          final c = item as Map<String, dynamic>;
          return SocialComment(
            id: c['id'] as String,
            author: c['author'] as String,
            message: c['message'] as String,
            own: c['own'] == true,
          );
        }).toList(),
        nextOffset: data['nextOffset'] as int?,
      );
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> addComment(
    String postId,
    String commentId,
    String message,
  ) async {
    try {
      await _dataSource.addComment(postId, commentId, message);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> removeComment(String postId, String commentId) async {
    try {
      await _dataSource.removeComment(postId, commentId);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<List<ModerationReport>> loadModerationReports() async {
    try {
      final data = await _dataSource.loadModerationReports();
      return data.map((item) {
        final r = item as Map<String, dynamic>;
        return ModerationReport(
          activityId: r['activityId'] as String,
          reporterId: r['reporterId'] as String,
          caption: r['caption'] as String,
          reason: r['reason'] as String,
        );
      }).toList();
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  @override
  Future<void> decideModerationReport(
    String activityId,
    String reporterId,
    String decision,
  ) async {
    try {
      await _dataSource.decideModerationReport(activityId, reporterId, decision);
    } catch (e) {
      throw SocialFailure(_mapError(e));
    }
  }

  String _mapError(Object e) =>
      e is LibraryFailure ? e.message : e.toString();
}
