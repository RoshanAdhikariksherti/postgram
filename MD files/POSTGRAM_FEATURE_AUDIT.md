# Postgram 功能实现审计

审计日期：2026-11-27。状态依据为静态源码与本次本地验证；未访问 Firebase 生产数据，也未通过模拟器端到端验收。

## 口径

- **PARTIAL**：找到业务实现但有明确占位、规则冲突、数据流断点或缺少验证。
- **UI ONLY / BACKEND ONLY**：仅当证据足够时使用。
- **BLOCKED**：外部环境限制导致无法验证。
- 不因文件/界面存在而标记 COMPLETE。对本次未跑的实时 Firebase 行为标为 BLOCKED 或 PARTIAL，而不是臆测正常。

## 功能状态总表

| 功能 | UI | 业务/状态 | Firebase/持久化 | 状态 | 证据与限制 |
|---|---|---|---|---|---|
| 登录/注册/登出 | 有新旧屏幕 | AuthRepository 含邮箱、Google、Apple、电话、访客与密码重置等逻辑 | Firebase Auth 直接调用；用户资料初始化路径需按 provider 核验 | PARTIAL | `features/authentication/repositories/auth_repository.dart`；`main.dart` 实际初始化 Firebase。未在真实 provider 上测注册/登录 |
| 密码恢复 | 有 forgot/reset 页面及路由 | 有 Auth 操作 | Firebase Auth | PARTIAL | 路由与 repository 存在；邮件送达及链接行为未外部验证 |
| Onboarding/Profile setup | 页面较多 | 有偏好和资料更新 | 本地偏好/用户资料混用 | PARTIAL | `features/onboarding/screens/`、`features/authentication/screens/`；旧 onboarding 子路径存在未匹配风险 |
| Profile/编辑资料/头像 | 有查看与编辑页面 | 资料查询、更新、用户名预约、上传逻辑存在 | Firestore/Storage | PARTIAL | `features/profiles/repositories/profile_repository.dart`；规则不允许删除用户名预约；头像上传路径需核规则 |
| Feed/Following/For You | 多个 Feed 页面 | 时间流与关注流代码存在；provider 某些分支仍返回 sample posts | Firestore 查询 | PARTIAL | `features/feed/repositories/feed_repository.dart`、`features/feed/providers/feed_provider.dart`；未实机测分页/空错状态 |
| 创建帖子/图片视频上传 | 多个创建与发布页面 | 有 post repository 与媒体服务；部分流程是演示/草稿或待完成 | Firestore/Storage | PARTIAL | `features/posts/repositories/post_repository.dart`、`features/posts/screens/`；本次测试因仓库未定义方法无法编译相关依赖 |
| Like/视图/收藏/转发 | Feed/post/bookmark 界面存在 | 有 repository 写操作 | Firestore | PARTIAL | 客户端字段名与 Firestore 规则允许字段集合存在差异；真实写操作未在 emulator 核验 |
| Comments/Replies | Comments 和 reply 页面 | 有增删查回复实现；另有旧/新 comments 数据模型 | Firestore | PARTIAL | `features/posts/repositories/comment_repository.dart` 与 `features/comments/repositories/comment_repository.dart`；规则未覆盖部分 comment 集合 |
| Follow/Unfollow/请求/屏蔽 | 多页面 | 有请求、审核、关注/取消、block 方法 | Firestore 跨用户写 | PARTIAL | `features/followers/repositories/follow_repository.dart`；规则的所有权条件与部分写入不匹配 |
| Search/Explore/hashtags | 搜索、发现、话题页面 | 多类型搜索及过滤逻辑存在；帖子搜索局限于取回数据再过滤 | Firestore/本地状态 | PARTIAL | `features/search/repositories/search_repository.dart`；索引、分页与权限未在线验证 |
| Stories/Highlights | 创建、查看、受众、发现、归档等页面 | Story 创建/查看、过期、viewer 标记逻辑；部分 highlight 导航/TODO | Firestore/Storage | PARTIAL | `features/stories/repositories/stories_repository.dart`；Storage 缺少 stories 路径规则；Functions 有过期清理代码但部署未知 |
| Reels | Feed、播放器、创建/服务页面 | Repository 含创建/like/save/comment；Cubit 标注分页 TODO；独立 viewer 使用 mock | Firestore/Storage | PARTIAL | `features/reels/`；Storage 缺少 reels 路径规则；mock Viewer 不能视为真实播放完成 |
| Messaging/Chat | 新旧聊天页面 | 消息流、会话、批量写入、语音媒体上传 | Firestore/Storage/FCM | PARTIAL | `features/messaging/repositories/chat_repository.dart`；Storage chats 规则未校验会话参与者；Cloud Function 仅源码已见 |
| Notifications/Push | 通知屏幕与服务 | FCM token 管理、前后台监听、点击路由、消息触发器 | Firestore + FCM | PARTIAL | `features/notifications/services/notification_service.dart`、`functions/index.js`；console/APNs/VAPID/部署状态未知 |
| Settings/Feed preferences | 设置界面 | 偏好、静音词等 repository | Firestore/local | PARTIAL | `features/settings/repositories/feed_preferences_repository.dart`；Firestore 缺少对应路径规则 |
| Polls | 创建和编辑 UI | 创建屏幕含保存数据库 TODO | 部分模型/本地流程 | UI ONLY / PARTIAL | `features/polls/screens/create_poll_screen.dart` TODO；投票数据读写未完整证实 |
| Two-factor auth | 多个 2FA 屏幕 | 生成/验证流程部分存在；发送短信/邮件为 TODO/stub | 未见可信交付服务 | PLACEHOLDER / PARTIAL | `features/two_factor_auth/services/two_factor_auth_service.dart`、repository；不能视为有效第二因素保护 |
| E2EE | 管理界面/状态 | 加密服务为 stub；加解密返回未加密内容/没有真实密钥交换 | 不可作为真实 E2EE | PLACEHOLDER | `features/encryption/services/encryption_service.dart`；高风险产品误标 |
| Voice notes | 录制/播放 UI、provider 测试 | 录音、上传部分代码；波形与时长 TODO | Storage/Firestore | PARTIAL | `features/voice_notes/`；测试仅本地 provider 行为 |
| 1:1 Calling | 通话页面、WebRTC/signaling 客户端 | 信令服务和 Node 服务骨架存在 | Firebase ID token + Socket.IO | PARTIAL / BLOCKED | `server/src/signaling/call_signaling.ts` 有编译风险；TURN 客户端值固定；实际通话未测 |
| Group calling/SFU | Group call 页面 | mediasoup 创建 worker/router 的部分骨架 | 自托管 server | PARTIAL / BLOCKED | 服务端未见完整 transport/producer/consumer 协商，worker 失败继续 fallback |
| Groups/Channels/Communities | UI、部分 repository | CRUD/成员能力局部存在 | Firestore | PARTIAL | rules 对 groups/communities 写权限过宽；真实权限隔离未证实 |
| Block/Report | 多处 model/页面/方法线索 | block 存储局部；完整 report 工作流未证实 | Firestore collection 未见相应规则 | UNKNOWN / PARTIAL | `AppConstants` 有 `reports` collection 常量，Firestore rules 未定义 `/reports` |
| Session management | 多个设置页面 | model/repository/cubit 存在 | 本地/Firestore，实际会话记录来源待验 | PARTIAL | 未通过真实多设备会话验证 |

## 实现缺口与占位证据

- 帖子仓库两处调用 `_normalizeSharedPostMap`，实际仅定义 `normalizeSharedPostMap`，致使依赖该文件的测试无法加载：`lib/features/posts/repositories/post_repository.dart:138-140,153-154,513-515`。
- 资料页 widget test 使用 `CachedNetworkImage`，但文件导入中没有该符号的 package：`test/profile_screen_test.dart:1-9,101`。
- TODO 明确标注：Following 使用 `'current_user'` 默认 uid、资料查询尚未实现、关注分页未实现：`features/followers/screens/following_screen.dart:39`、`features/followers/controllers/following_controller.dart:143,159-167`；Reels 分页 TODO：`features/reels/cubits/reels_cubit.dart:84-104`；Poll 保存 TODO：`features/polls/screens/create_poll_screen.dart:470`；照片上传 TODO：`features/profiles/screens/edit_profile_photo_screen.dart:112`；Story Highlight 导航 TODO：`features/story_highlights/screens/story_highlights_screen.dart:170-171`；多图编辑和裁剪 TODO：`features/posts/screens/multiple_images_screen.dart:149-155`。
- 2FA 的短信与邮件发送显式留空：`features/two_factor_auth/services/two_factor_auth_service.dart:133-177`，不能当作有效 MFA。
- E2EE 名称与实际行为不符：`features/encryption/services/encryption_service.dart` 使用 mock key/简化处理，`decrypt` 返回输入密文内容；不能承诺端到端加密。
- `features/reels/screens/reel_viewer_screen.dart` 展示 mock Reel 内容；与正式 Reels feed 屏幕分开，不能据此声称真实视频播放完整。

## 页面与路由盘点

- 共发现 149 个 screen/page 类、137 个类名唯一；同名类包括 `LoginScreen`、`ProfileScreen`、`ExploreScreen`、`CreatePostScreen`、`SearchScreen` 等，说明新旧实现并存。
- `lib/core/network/app_router.dart` 有 104 条 `path:` 声明；主 shell 路由涵盖 `/home`、`/explore`、`/reels`、`/messaging`、`/profile`、`/settings` 等。
- 旧界面仍存在若干字符串跳转与当前路由不同的路径，例如旧消息 `/messages` 与正式 `/messaging`、旧注册 `/signup` 与正式 `/register`、旧视频创建 `/video-creation` 与 `/video-editor`。若旧屏幕仍被触发，这些调用需要运行时路由测试确认。
- `test/` 共 12 个 Dart 文件；自动测试本次运行中 16 项通过、4 个测试文件加载失败。`integration_tests.dart`、`comprehensive_test_script.dart` 等偏模型/工具检查，不等同于 Firebase 集成或用户旅程端到端验收。

## 完成度声明

本次没有任何功能被标记 COMPLETE：即便部分单元测试通过，也不足以证明产品完整功能。源代码可确认存在多个业务实现，但 Firebase 规则差异、模拟器未连接、外部项目配置不可见以及 UI 未运行，均限制端到端结论。
