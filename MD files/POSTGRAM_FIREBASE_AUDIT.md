# Postgram Firebase 与后端审计

审计日期：2026-11-27。只审阅本地客户端代码、规则与配置；未连接 Firebase Console、生产环境或模拟器，未进行数据写入。

## 总结

Firebase Core、Auth、Firestore、Storage、Messaging、Analytics 的 Flutter 依赖和客户端代码存在，入口确实初始化 Firebase。`firebase.json` 指向本地 `firestore.rules`、`storage.rules` 并定义 emulator 端口。但规则与客户端实际集合/字段/路径不完全一致，且部分规则授权范围明显宽泛；这些是从本地配置得出的高置信风险，不代表已确认线上部署了相同规则。

**外部状态未知：**项目控制台设置、认证 provider 开启状态、已部署规则版本、复合索引、Storage bucket CORS、函数部署/区域、FCM/APNs/VAPID 凭据、应用签名、生产数据、实际 Emulator 连通性均未核验。禁止据本地配置声称服务端已正常运行。

## Firebase Core 与项目配置

- `lib/main.dart:7-12` 先绑定 Flutter，再使用 `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`，随后运行 `ProviderScope`。
- 入口导入根目录 `lib/firebase_options.dart`。配置项目 ID `postgram-51dc3`；Linux 分支抛 `UnsupportedError`：`lib/firebase_options.dart:17-40`。
- `lib/core/config/firebase_options.dart` 另有一套不同 project ID 与占位 API 配置；本次入口未引用。重复来源增加错误环境配置风险。
- `firebase.json:25-30` 配置本地规则路径；`:31-58` 定义 Auth 9099、Firestore 8081、Storage 9199、Functions 5001 等 emulator。配置端口不等于 app 已连接 emulator。
- `lib/core/config/app_constants.dart:56-72` 声明 `USE_FIREBASE_EMULATOR` 与 host/端口，但对 `lib/` 的源码检索未找到该变量被实际用于 Firebase `useEmulator` 初始化。`main.dart` 直接初始化项目配置，因此存在“按注释启动 emulator 仍可能连接真实项目”的风险；未实际运行以免产生外部副作用。
- `firebase.json` 没有 Functions source/runtime 配置段；项目有 `functions/index.js`，但本地文件不足以确认部署绑定。

## Authentication

Auth repository 中包含邮箱注册/登录、登出、密码重置、Google/Apple、电话 OTP、匿名登录/升级等代码：`lib/features/authentication/repositories/auth_repository.dart`。但未通过真实 Firebase provider 测试。

审阅观察：

- Google 登录对用户 profile 创建失败有捕获/记录路径；不同 provider 是否统一初始化资料需核验。
- 账户删除方法当前只删除 Firebase Auth 用户，未见同一方法清理 Firestore 用户文档、用户名预约、Storage 媒体及关联内容；具体数据删除策略不明。
- 资料文档含 FCM token，而规则允许任意认证用户读取任意用户文档（下节），存在敏感 token 暴露面。
- 控制台 provider 设置、邮件模板、电话验证/区域限制、密码策略和 session 生命周期外部不可见。

## Firestore 规则审查

规则证据见 `firestore.rules`。

| 路径/规则 | 本地授权 | 风险与客户端关系 |
|---|---|---|
| `/users/{userId}` `:27-30` | 任意已认证用户 read；仅本人 create/update；不允许 delete | 用户 profile 可读字段与私密字段未分离；客户端把 `fcmToken` 写入该文档，token 对所有登录用户可读（高） |
| `users/{uid}/followers` `:32-35` | 任意认证用户读写任意人的 follower 子集合 | 可伪造关系边/操纵关注数据（高） |
| `users/{uid}/following` `:37-40` | 任意认证用户可读；只有 uid 本人写 | follow repository 的双边关系/审核更新可能被拒绝（高功能风险） |
| `follow_requests` `:46-49` | 所有认证用户任意读写 | 可跨用户读取、创建、篡改/删除关注申请（高） |
| `usernames` `:52-55` | 公开读；认证用户 create；没有 update/delete | 资料 repository 删除旧用户名预约，但规则不允许删除；用户名争抢/占位需要 transaction 与验证（高功能风险） |
| `posts` `:58-65` | 认证读；作者创建/删除；作者任意更新；非作者限白名单字段 | 白名单字段为 `likesCount`、`likedByUids`、`repostsCount`、`repostedByUids`、`commentsCount`、`viewsCount`、`bookmarksCount`。客户端多个 repository 使用 `likeCount`/`likedBy`/`viewCount` 等名称；预计部分写入会被拒绝，需 emulator 实证（高） |
| `conversations`/messages `:68-78` | 会话参与者读写；消息读/建需参与者，更新/删限作者 | 父文档缺失时 `resource.data` 访问与查询授权需 emulator 检验； Storage 附件路径另外没有参与者校验（见下节） |
| `groups` `:81-84`、`communities` `:91-95` | 所有认证用户全读写 | 未限制 owner/member/admin、字段或创建者（高安全风险） |
| `channels` `:86-89` | 认证可读；写要求 uid 在 `adminUids` | 读取范围宽；是否严格校验成员/字段依赖数据 schema |
| `stories` `:97-105` | 认证读；作者创建/删除；viewer update 限 affectedKeys | 更新仅限制字段名 `viewerUids`，没有在规则中强制调用者只能把自身 uid 添加进去；可被认证用户改写整个 viewer 列表（高） |
| `calls` `:107-110` | 所有认证用户全读写 | 通话记录缺少参与者/owner 隔离（高） |
| `notifications` `:112-117` | 收件人读/改/删；创建者可把 actorUid 设置为本人 | 未见服务端验证 actor 与具体事件/目标关系；客户端写入是否始终可信需审查 |
| 未匹配集合 | 默认拒绝 | 客户端使用 comments、reels、reel_comments、feed_preferences、reports、poll_votes 等路径但规则无匹配（部分可能用子集合或其他集合映射），大量操作可能被拒绝，需根据具体 repository 精确核对 |

需要注意 Firestore 规则不是过滤器：查询必须满足允许条件。当前广泛用户集合和通知实现的查询能否满足规则，必须用 emulator 与实际 query 覆盖验证。

## Storage 规则审查

`storage.rules`：

- `/avatars/{userId}/...`、`/covers/{userId}/...`、`/posts/{userId}/...`：认证用户可读，写入限 uid 对应 owner：`:5-18`。未限制 MIME、文件大小或内容类型；下载可读范围为所有登录用户。
- `/chats/{conversationId}/...`：任意认证用户读写：`:20-22`，没有确认该用户是会话参与者。聊天媒体私密性存在高风险。
- 未匹配 `/stories/` 与 `/reels/` 路径；客户端分别使用这些路径上传媒体，因此默认应拒绝，除非实际上传路径/部署规则不同。
- 没有 Firebase Storage emulator/生产测试，以上是静态规则发现。

## Cloud Functions 与 FCM

`functions/index.js` 当前可见两项：

1. Firestore 新聊天消息触发器读取会话参与者，向除发送者以外的人发 FCM，并清理失效 token：`:41-101`。
2. 每两小时查询并删除过期 Story：`:103-120`。

Flutter 客户端有通知权限、token 保存、前后台消息与通知点击处理代码：`lib/features/notifications/services/notification_service.dart`。但 APNs 配置、Web Push/VAPID、Android channel、Functions 部署与规则上线状态未知。Functions 使用 `users/{uid}.fcmToken`，该字段受用户文档宽泛 read 规则影响。

## Functions/自托管信令后端

- `server/src/index.ts:43-59` 校验 Firebase ID token；但 Socket.IO 和 Express CORS 使用通配 `*`（`:18-28`）。认证本身不等于房间授权。
- `room:create`、`room:join`、producer/consumer、mute/camera 事件按客户端 roomId 操作；`:89-126` 未验证用户是否被邀请、属于对应 Firestore call/room 或有主持人权限。`room:end` 直接广播，没有实施紧邻注释声称的 owner/moderator 验证。
- `server/src/signaling/call_signaling.ts:91-123` 中 Busy 分支于 `session` 声明（115 行）前写 `session.state`（97 行），存在编译错误风险。
- TURN 客户端硬编码固定 credential：`lib/core/config/app_constants.dart:9-16`。服务端 `TurnAuthManager` 预留 HMAC 临时 credential，但默认 secret 仍是硬编码：`server/src/turn/turn_auth.ts:10-27`；本地调用接线与部署未确认。客户端固定值不应作为秘密。
- `MediasoupSFUServer.initialize()` 失败后仅 log 并继续，router 创建在 worker 不存在时返回 null；当前可见代码仅建 Router，完整 transport/producer/consumer 生命周期未证实：`server/src/sfu/mediasoup_server.ts:8-53`。
- `server/src/index.ts` 使用环境变量 PORT，未从源码验证 TLS/反向代理、速率限制持久化、Socket room 隔离与服务部署。

## Firebase 风险结论

1. **高：**Firestore 对所有登录用户开放用户主文档读取，客户端将 FCM token 放在其中。
2. **高：**关注请求、群组、社区、通话等规则访问范围过宽；Story viewer 更新可由任意认证用户重写列表。
3. **高：**Storage chat 文件规则不检验会话成员，图片/视频可被其他认证用户访问和覆盖。
4. **高（功能）：**Rules 未定义多项客户端 collection/path；字段白名单与客户端计数器命名不同；Stories/Reels Storage 路径缺规则。
5. **中高：**模拟器常量似乎未连接；调试时可能触达真实 Firebase。
6. **中高：**账号删除只删 Auth 身份、未见关联数据清理策略，可能留下孤儿数据。
7. **外部未知：**规则部署状态、索引、provider、真实 Storage、FCM 与 Functions 运行状态都不能从本地确认。

生产操作前应先建立本地演示项目/仿真器且验证应用确实连接模拟器；规则整改需按用户身份/数据字段设计并通过 Emulator Rules Unit Testing 验证，不能直接对生产配置试验。
