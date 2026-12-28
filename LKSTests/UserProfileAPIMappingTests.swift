import Foundation
import XCTest
@testable import LKS

@MainActor
final class UserProfileAPIMappingTests: XCTestCase {
    override func tearDown() {
        MockURLProtocol.handler = nil
        super.tearDown()
    }

    func testPublicUserHomeSendsZeroBasedPageAndMapsProfileRelationBooksAndPagination() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "profile": {
                  "uid": 77,
                  "nickname": "星野",
                  "avatar": "https://img.example.test/u.png",
                  "signature": "喜欢轻小说",
                  "level": {"name": "骑士", "level": 5},
                  "medals": ["资深读者", "评论家"]
                },
                "stats": {"followers": 120, "following": 8, "publish_articles": 3},
                "relation": {
                  "followed": 1,
                  "is_self": 0,
                  "can_follow": 1,
                  "can_dm": 1,
                  "dm_disabled_reason": "",
                  "blocked": 0
                },
                "publish": {
                  "books": {
                    "list": [
                      {
                        "book_id": 1338,
                        "title": "测试书",
                        "author_name": "作者",
                        "cover_url": "https://img.example.test/c.png"
                      }
                    ],
                    "page_info": {"cur": 2, "size": 20, "count": 41, "has_next": 1}
                  }
                },
                "modules": {
                  "public_bookshelf": {"visible": 1}
                }
              }
            }
            """)
        }
        let client = makeClient(securityKey: "key-77")

        let page = try await client.publicUserHome(uid: 77, page: 2, pageSize: 20)

        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.host, "main.example.test")
        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/public-user-home-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["uid"] as? Int, 77)
        XCTAssertEqual(body["page"] as? Int, 2)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertEqual(body["security_key"] as? String, "key-77")

        XCTAssertEqual(page.user.uid, 77)
        XCTAssertEqual(page.user.nickname, "星野")
        XCTAssertEqual(page.user.avatarURL, URL(string: "https://img.example.test/u.png"))
        XCTAssertEqual(page.user.levelName, "骑士")
        XCTAssertEqual(page.user.level, 5)
        XCTAssertEqual(page.user.levelText, "骑士")
        XCTAssertEqual(page.user.signature, "喜欢轻小说")
        XCTAssertEqual(page.user.badges, ["资深读者", "评论家"])
        XCTAssertEqual(page.user.followerCount, 120)
        XCTAssertEqual(page.user.followingCount, 8)
        XCTAssertEqual(page.user.publishArticleCount, 3)

        XCTAssertTrue(page.relation.followed)
        XCTAssertFalse(page.relation.isSelf)
        XCTAssertTrue(page.relation.canFollow)
        XCTAssertTrue(page.relation.canDM)
        XCTAssertNil(page.relation.dmDisabledReason)
        XCTAssertFalse(page.relation.blocked)

        XCTAssertEqual(page.books.map(\.id), [1338])
        XCTAssertEqual(page.books.first?.title, "测试书")
        XCTAssertEqual(page.booksPage, 2)
        XCTAssertTrue(page.booksHasMore)
        XCTAssertEqual(page.booksTotal, 41)
        XCTAssertEqual(page.bookshelfSummary, PublicBookshelfSummary(visible: true, reason: nil))
    }

    func testPublicUserHomeMapsCamelCaseLevelDefaultsAndHiddenBookshelfReason() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "user": {
                  "uid": 88,
                  "nickname": "夜航",
                  "avatar_url": "https://img.example.test/v.png",
                  "bio": "签名",
                  "level": 3,
                  "medals": [{"name": "徽章A"}, {"label": "徽章B"}]
                },
                "publish": {
                  "books": {
                    "items": [],
                    "pagination": {"page": 0, "page_size": 10, "total": 0, "page_count": 0}
                  }
                },
                "modules": {
                  "public_bookshelf": {"visible": 0, "reason": "对方未公开书架"}
                }
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.publicUserHome(uid: 88, page: 1, pageSize: 10)

        XCTAssertEqual(page.user.uid, 88)
        XCTAssertEqual(page.user.nickname, "夜航")
        XCTAssertEqual(page.user.avatarURL, URL(string: "https://img.example.test/v.png"))
        XCTAssertEqual(page.user.levelName, nil)
        XCTAssertEqual(page.user.level, 3)
        XCTAssertEqual(page.user.levelText, "Lv.3")
        XCTAssertEqual(page.user.signature, "签名")
        XCTAssertEqual(page.user.badges, ["徽章A", "徽章B"])
        XCTAssertFalse(page.relation.followed)
        XCTAssertFalse(page.relation.isSelf)
        XCTAssertTrue(page.relation.canFollow)
        XCTAssertFalse(page.relation.canDM)
        XCTAssertFalse(page.relation.blocked)
        XCTAssertTrue(page.books.isEmpty)
        XCTAssertEqual(page.booksPage, 1)
        XCTAssertFalse(page.booksHasMore)
        XCTAssertEqual(page.booksTotal, 0)
        XCTAssertEqual(page.bookshelfSummary, PublicBookshelfSummary(visible: false, reason: "对方未公开书架"))
    }

    func testPublicUserBookshelfMapsVisibleListAndOneBasedPagination() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "visible": 1,
                "list": [
                  {"book_id": 7, "title": "公开书架书", "author_name": "作者"}
                ],
                "page_info": {"cur": 2, "size": 20, "count": 25, "has_next": 1}
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.publicUserBookshelf(uid: 77, page: 2, pageSize: 20)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/bff/public-user-bookshelf-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["uid"] as? Int, 77)
        XCTAssertEqual(body["page"] as? Int, 2)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertNil(body["security_key"])

        XCTAssertTrue(page.visible)
        XCTAssertNil(page.reason)
        XCTAssertEqual(page.books.map(\.id), [7])
        XCTAssertEqual(page.page, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.total, 25)
    }

    func testPublicUserBookshelfMapsHiddenReason() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "visible": 0,
                "reason": "对方设置了书架不可见",
                "list": [{"book_id": 1, "title": "不应显示"}]
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.publicUserBookshelf(uid: 77, page: 1, pageSize: 20)

        XCTAssertFalse(page.visible)
        XCTAssertEqual(page.reason, "对方设置了书架不可见")
        XCTAssertTrue(page.books.isEmpty)
        XCTAssertEqual(page.page, 1)
        XCTAssertFalse(page.hasMore)
    }

    func testUserFollowingAndFollowersUseOneBasedPagination() async throws {
        var requests: [CapturedRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            let json: String
            if responseIndex == 0 {
                json = """
                {
                  "code": 0,
                  "data": {
                    "list": [
                      {
                        "uid": 11,
                        "nickname": "甲",
                        "avatar": "https://img.example.test/a.png",
                        "level": {"name": "平民", "level": 1},
                        "signature": "签名甲",
                        "followed": 1
                      },
                      {
                        "user": {
                          "uid": 12,
                          "nickname": "乙",
                          "avatar_url": "https://img.example.test/b.png",
                          "level": 2
                        },
                        "relation": {"followed": 0}
                      }
                    ],
                    "page_info": {"cur": 2, "size": 20, "count": 30, "has_next": 1}
                  }
                }
                """
            } else {
                json = """
                {
                  "code": 0,
                  "data": {
                    "items": [
                      {"uid": 21, "nickname": "丙"}
                    ],
                    "pagination": {"page": 1, "page_size": 20, "total": 1, "page_count": 1}
                  }
                }
                """
            }
            responseIndex += 1
            return Self.response(json: json)
        }
        let client = makeClient(securityKey: "secret")

        let following = try await client.userFollowing(uid: 77, page: 2, pageSize: 20)
        let followers = try await client.userFollowers(uid: 77, page: 1, pageSize: 20)

        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/user-following-v1")
        let followingBody = try XCTUnwrap(requests[0].body)
        XCTAssertEqual(followingBody["uid"] as? Int, 77)
        XCTAssertEqual(followingBody["page"] as? Int, 2)
        XCTAssertEqual(followingBody["pageSize"] as? Int, 20)
        XCTAssertEqual(followingBody["security_key"] as? String, "secret")
        XCTAssertEqual(requests[1].path, "/api/pc-proxy/api/bff/user-followers-v1")
        let followersBody = try XCTUnwrap(requests[1].body)
        XCTAssertEqual(followersBody["page"] as? Int, 1)

        XCTAssertEqual(following.users.map(\.uid), [11, 12])
        XCTAssertEqual(following.users.first?.nickname, "甲")
        XCTAssertEqual(following.users.first?.avatarURL, URL(string: "https://img.example.test/a.png"))
        XCTAssertEqual(following.users.first?.levelName, "平民")
        XCTAssertEqual(following.users.first?.level, 1)
        XCTAssertEqual(following.users.first?.signature, "签名甲")
        XCTAssertTrue(following.users.first?.followed ?? false)
        XCTAssertEqual(following.users.last?.nickname, "乙")
        XCTAssertEqual(following.users.last?.levelText, "Lv.2")
        XCTAssertFalse(following.users.last?.followed ?? true)
        XCTAssertEqual(following.page, 2)
        XCTAssertTrue(following.hasMore)
        XCTAssertEqual(following.total, 30)

        XCTAssertEqual(followers.users.map(\.uid), [21])
        XCTAssertEqual(followers.page, 1)
        XCTAssertFalse(followers.hasMore)
        XCTAssertEqual(followers.total, 1)
    }

    func testToggleUserFollowSendsActAndSecurityKeyAndMapsResult() async throws {
        var requests: [CapturedRequest] = []
        var responseIndex = 0
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            let json: String
            if responseIndex == 0 {
                json = """
                {"code": 0, "data": {"followed": 1, "follower_count": 121}}
                """
            } else {
                json = """
                {"code": 0, "data": {}}
                """
            }
            responseIndex += 1
            return Self.response(json: json)
        }
        let client = makeClient(securityKey: "secret")

        let followed = try await client.toggleUserFollow(uid: 77, follow: true)
        let unfollowed = try await client.toggleUserFollow(uid: 77, follow: false)

        XCTAssertEqual(requests[0].path, "/api/pc-proxy/api/bff/toggle-user-follow-v1")
        let followBody = try XCTUnwrap(requests[0].body)
        XCTAssertEqual(followBody["uid"] as? Int, 77)
        XCTAssertEqual(followBody["act"] as? String, "follow")
        XCTAssertEqual(followBody["security_key"] as? String, "secret")
        XCTAssertTrue(followed.followed)
        XCTAssertEqual(followed.followerCount, 121)

        let unfollowBody = try XCTUnwrap(requests[1].body)
        XCTAssertEqual(unfollowBody["act"] as? String, "unfollow")
        XCTAssertFalse(unfollowed.followed)
        XCTAssertNil(unfollowed.followerCount)
    }

    func testMyProfileMapsNestedAndDirectProfile() async throws {
        var responseIndex = 0
        MockURLProtocol.handler = { _ in
            let json: String
            if responseIndex == 0 {
                json = """
                {
                  "code": 0,
                  "data": {
                    "profile": {
                      "uid": 42,
                      "nickname": "我",
                      "avatar": "https://img.example.test/me.png",
                      "level": {"name": "作者", "level": 9},
                      "signature": "我的签名"
                    },
                    "stats": {"followers": 5, "following": 6}
                  }
                }
                """
            } else {
                json = """
                {
                  "code": 0,
                  "data": {
                    "uid": 43,
                    "nickname": "直接字段",
                    "avatar_url": "https://img.example.test/direct.png",
                    "signature": "直接签名"
                  }
                }
                """
            }
            responseIndex += 1
            return Self.response(json: json)
        }
        let client = makeClient(securityKey: "secret")

        let nested = try await client.myProfile()
        let direct = try await client.myProfile()

        XCTAssertEqual(nested.uid, 42)
        XCTAssertEqual(nested.nickname, "我")
        XCTAssertEqual(nested.avatarURL, URL(string: "https://img.example.test/me.png"))
        XCTAssertEqual(nested.levelName, "作者")
        XCTAssertEqual(nested.level, 9)
        XCTAssertEqual(nested.signature, "我的签名")
        XCTAssertEqual(nested.followerCount, 5)
        XCTAssertEqual(nested.followingCount, 6)

        XCTAssertEqual(direct.uid, 43)
        XCTAssertEqual(direct.nickname, "直接字段")
        XCTAssertEqual(direct.avatarURL, URL(string: "https://img.example.test/direct.png"))
        XCTAssertEqual(direct.signature, "直接签名")
    }

    func testMyProfileMapsCoinLevelAndEquippedMedalsFromSiteShape() async throws {
        MockURLProtocol.handler = { _ in
            Self.response(json: """
            {
              "code": 0,
              "data": {
                "profile": {
                  "uid": 1426391,
                  "nickname": "ccvon",
                  "avatar": "https://api.lightnovel.fun/static/my_avatar_default_logged.png",
                  "sign": "TA什么都没留下",
                  "passer": 0,
                  "exp": 140,
                  "level": 1,
                  "level_name": "平民",
                  "next_exp": 251,
                  "coin": 413,
                  "balance": 0,
                  "medals": [
                    {"medal_id": 1, "name": "签到达人", "image": "//img.example.test/m.png", "equipped": 1},
                    {"medal_id": 2, "name": "未佩戴", "image": "//img.example.test/n.png", "equipped": 0}
                  ],
                  "followers": 2,
                  "following": 3,
                  "publish_articles": 4
                },
                "stats": {"following": 3, "followers": 2, "publish_articles": 4}
              }
            }
            """)
        }
        let client = makeClient(securityKey: "secret")

        let user = try await client.myProfile()

        XCTAssertEqual(user.uid, 1426391)
        XCTAssertEqual(user.nickname, "ccvon")
        XCTAssertEqual(
            user.avatarURL?.absoluteString,
            "https://api.lightnovel.fun/static/my_avatar_default_logged.png"
        )
        XCTAssertEqual(user.signature, "TA什么都没留下")
        XCTAssertEqual(user.levelName, "平民")
        XCTAssertEqual(user.level, 1)
        XCTAssertEqual(user.exp, 140)
        XCTAssertEqual(user.nextExp, 251)
        XCTAssertEqual(user.coinBalance, 413)
        XCTAssertFalse(user.isBrave)
        XCTAssertEqual(user.medalBadges.map(\.name), ["签到达人"])
        XCTAssertEqual(user.medalBadges.first?.imageURL?.absoluteString, "https://img.example.test/m.png")
        XCTAssertEqual(user.badges, ["签到达人"])
    }

    func testUserFeedSendsCursorAndMapsDynamicItems() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "list": [
                  {
                    "dynamic_id": 501,
                    "author": {
                      "uid": 77,
                      "nickname": "星野",
                      "avatar": "https://img.example.test/u.png",
                      "medals": ["资深"]
                    },
                    "event_type": "short_post",
                    "title": "标题",
                    "summary": "摘要",
                    "content": "完整正文",
                    "media": [
                      "https://img.example.test/1.jpg",
                      {"url": "https://img.example.test/2.jpg", "width": 800, "height": 600}
                    ],
                    "topic_tags": ["轻小说", {"id": 5, "name": "推荐"}],
                    "stats": {"like_count": 3, "comment_count": 2, "favorite_count": 1},
                    "interaction_state": {"liked": 1, "favorited": 0, "read": 1},
                    "feed_time": "2026-12-27 10:00:00",
                    "target_brief": {
                      "book_id": 1338,
                      "title": "测试书",
                      "cover_url": "https://img.example.test/c.png"
                    }
                  }
                ],
                "page_info": {"cur": 1, "size": 20, "count": 1, "has_next": 0},
                "next_cursor": ""
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.userFeed(uid: 77, cursor: nil, page: 1, pageSize: 20)

        XCTAssertEqual(requests.first?.path, "/api/pc-proxy/api/dynamic/get-user-feed-v1")
        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["author_uid"] as? Int, 77)
        XCTAssertEqual(body["cursor"] as? String, "")
        XCTAssertEqual(body["page_size"] as? Int, 20)
        XCTAssertEqual(body["pageSize"] as? Int, 20)
        XCTAssertNil(body["security_key"])

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.id, 501)
        XCTAssertEqual(item.author.uid, 77)
        XCTAssertEqual(item.author.nickname, "星野")
        XCTAssertEqual(item.author.avatarURL, URL(string: "https://img.example.test/u.png"))
        XCTAssertEqual(item.author.medals, ["资深"])
        XCTAssertEqual(item.eventType, "short_post")
        XCTAssertEqual(item.content, "完整正文")
        XCTAssertEqual(
            item.media.map(\.url.absoluteString),
            ["https://img.example.test/1.jpg", "https://img.example.test/2.jpg"]
        )
        XCTAssertEqual(item.media.last?.width, 800)
        XCTAssertEqual(item.topics.map(\.name), ["轻小说", "推荐"])
        XCTAssertEqual(item.topics.last?.id, "5")
        XCTAssertEqual(item.likeCount, 3)
        XCTAssertEqual(item.commentCount, 2)
        XCTAssertEqual(item.favoriteCount, 1)
        XCTAssertTrue(item.liked)
        XCTAssertFalse(item.favorited)
        XCTAssertTrue(item.read)
        XCTAssertNotNil(item.time)
        XCTAssertEqual(
            item.bookReference,
            DynamicBookReference(
                bookID: 1338,
                title: "测试书",
                coverURL: URL(string: "https://img.example.test/c.png")
            )
        )
        XCTAssertEqual(page.page, 1)
        XCTAssertFalse(page.hasMore)
        XCTAssertNil(page.nextCursor)
        XCTAssertEqual(page.total, 1)
    }

    func testUserFeedMapsCamelCaseCursorPagination() async throws {
        var requests: [CapturedRequest] = []
        MockURLProtocol.handler = { request in
            requests.append(try Self.capture(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "items": [
                  {
                    "dynamicId": 601,
                    "author": {"uid": 9, "nickname": "作者", "level": {"name": "平民", "level": 1}},
                    "summary": "只有摘要",
                    "media": [],
                    "topicTags": [{"id": 9, "title": "话题"}],
                    "likeCount": 4,
                    "commentCount": 1,
                    "favoriteCount": 2,
                    "liked": 1,
                    "favorited": 1,
                    "read": 0,
                    "feedTime": 1766800000,
                    "targetBrief": {"bookId": 12, "title": "关联书"}
                  }
                ],
                "cursor": "next-page",
                "has_more": 1
              }
            }
            """)
        }
        let client = makeClient()

        let page = try await client.userFeed(uid: 9, cursor: "prev-page", page: 2, pageSize: 10)

        let body = try XCTUnwrap(requests.first?.body)
        XCTAssertEqual(body["cursor"] as? String, "prev-page")

        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.id, 601)
        XCTAssertEqual(item.content, "只有摘要")
        XCTAssertEqual(item.topics.map(\.name), ["话题"])
        XCTAssertEqual(item.topics.first?.id, "9")
        XCTAssertEqual(item.likeCount, 4)
        XCTAssertEqual(item.commentCount, 1)
        XCTAssertEqual(item.favoriteCount, 2)
        XCTAssertTrue(item.liked)
        XCTAssertTrue(item.favorited)
        XCTAssertFalse(item.read)
        XCTAssertNotNil(item.time)
        XCTAssertEqual(item.bookReference?.bookID, 12)
        XCTAssertEqual(item.bookReference?.title, "关联书")
        XCTAssertEqual(page.page, 2)
        XCTAssertTrue(page.hasMore)
        XCTAssertEqual(page.nextCursor, "next-page")
    }

    func testRealSiteFieldNamesMapProfileModulesPrivacyFollowCountAndSign() async throws {
        var responseIndex = 0
        MockURLProtocol.handler = { _ in
            let json: String
            if responseIndex == 0 {
                json = """
                {
                  "code": 0,
                  "data": {
                    "uid": 900013815,
                    "viewer_uid": 0,
                    "profile": {
                      "uid": 900013815,
                      "nickname": "Wangsanmutou",
                      "avatar": "https://img.example.test/a.png",
                      "sign": "TA什么都没留下",
                      "level": 1,
                      "level_name": "平民",
                      "identity_labels": ["原创作者"],
                      "level_info": {"exp": 0, "level": 1, "name": "平民"},
                      "medals": [{"name": "资深"}],
                      "followers": 3,
                      "following": 4,
                      "fans_count": 3
                    },
                    "stats": {"following": 4, "followers": 3, "publish_articles": 2},
                    "relation": {
                      "relation_state": "not_following",
                      "followed": 0,
                      "is_self": 0,
                      "blocked": 0,
                      "can_follow": 0,
                      "can_dm": 0,
                      "dm_disabled_reason": "请先登录"
                    },
                    "publish": {
                      "books": {
                        "list": [],
                        "page_info": {"count": 0, "size": 5, "cur": 1, "has_next": 0}
                      }
                    },
                    "modules": {"public_bookshelf": 1},
                    "privacy": {"bookshelf_visible": 1}
                  }
                }
                """
            } else {
                json = """
                {
                  "code": 0,
                  "data": {
                    "list": [
                      {
                        "uid": 1285449,
                        "nickname": "末影服LS",
                        "avatar": "https://img.example.test/x.png",
                        "sign": "补档留言",
                        "relation_state": "not_following",
                        "followed": 0
                      }
                    ],
                    "count": 95,
                    "page_info": {"count": 95, "size": 1, "cur": 1, "has_next": 1},
                    "pagination": {"page": 1, "page_size": 1, "total": 95, "page_count": 95}
                  }
                }
                """
            }
            responseIndex += 1
            return Self.response(json: json)
        }
        let client = makeClient()

        let home = try await client.publicUserHome(uid: 900013815, page: 1, pageSize: 5)
        let followers = try await client.userFollowers(uid: 900013815, page: 1, pageSize: 1)

        XCTAssertEqual(home.user.signature, "TA什么都没留下")
        XCTAssertEqual(home.user.levelName, "平民")
        XCTAssertEqual(home.user.level, 1)
        XCTAssertEqual(home.user.badges, ["资深", "原创作者"])
        XCTAssertEqual(home.user.followerCount, 3)
        XCTAssertEqual(home.user.followingCount, 4)
        XCTAssertEqual(home.relation.dmDisabledReason, "请先登录")
        XCTAssertEqual(home.bookshelfSummary?.visible, true)
        XCTAssertEqual(home.booksPage, 1)
        XCTAssertFalse(home.booksHasMore)

        XCTAssertEqual(followers.users.map(\.uid), [1285449])
        XCTAssertEqual(followers.users.first?.signature, "补档留言")
        XCTAssertFalse(followers.users.first?.followed ?? true)
        XCTAssertEqual(followers.total, 95)
        XCTAssertTrue(followers.hasMore)
    }

    func testPublicBookshelfPrivacyReasonCodeAndOneBasedRequestPageConversion() async throws {
        var bodies: [[String: Any]] = []
        MockURLProtocol.handler = { request in
            bodies.append(try Self.bodyJSON(request))
            return Self.response(json: """
            {
              "code": 0,
              "data": {
                "visible": 0,
                "privacy": {"bookshelf_visible": 0, "reason_code": "private"},
                "list": [{"book_id": 1, "title": "隐藏书"}],
                "pagination": {"page": 1, "page_size": 20, "total": 10, "page_count": 1},
                "page_info": {"count": 10, "size": 20, "cur": 1, "has_next": 0}
              }
            }
            """)
        }
        let client = makeClient()

        _ = try await client.publicUserBookshelf(uid: 77, page: 1, pageSize: 20)
        _ = try await client.publicUserBookshelf(uid: 77, page: 2, pageSize: 20)
        let hidden = try await client.publicUserBookshelf(uid: 77, page: 1, pageSize: 20)

        XCTAssertEqual(bodies[0]["page"] as? Int, 1)
        XCTAssertEqual(bodies[1]["page"] as? Int, 2)
        XCTAssertFalse(hidden.visible)
        XCTAssertEqual(hidden.reason, "对方未公开书架")
        XCTAssertTrue(hidden.books.isEmpty)
        XCTAssertFalse(hidden.hasMore)
    }

    private func makeClient(securityKey: String? = nil) -> BFFAPIClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return BFFAPIClient(
            baseURL: URL(string: "https://main.example.test/api/pc-proxy")!,
            commentBaseURL: URL(string: "https://comment.example.test/pc-comment-proxy")!,
            session: URLSession(configuration: config),
            sessionProvider: StaticSessionProvider(key: securityKey)
        )
    }

    private struct CapturedRequest {
        let host: String?
        let path: String?
        let body: [String: Any]
    }

    private static func capture(_ request: URLRequest) throws -> CapturedRequest {
        CapturedRequest(
            host: request.url?.host,
            path: request.url?.path,
            body: try bodyJSON(request)
        )
    }

    private static func bodyJSON(_ request: URLRequest) throws -> [String: Any] {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 4096)
            var collected = Data()
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else {
                    break
                }
                collected.append(buffer, count: count)
            }
            data = collected
        }
        let unwrapped = try XCTUnwrap(data)
        let object = try JSONSerialization.jsonObject(with: unwrapped)
        return try XCTUnwrap(object as? [String: Any])
    }

    private static func response(json: String, statusCode: Int = 200) -> (HTTPURLResponse, Data) {
        let response = HTTPURLResponse(
            url: URL(string: "https://main.example.test")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        return (response, Data(json.utf8))
    }
}
