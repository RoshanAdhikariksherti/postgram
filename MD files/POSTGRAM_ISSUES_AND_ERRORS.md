# Postgram 问题与错误登记

审计日期：2026-11-27。只记录有本地代码/配置/命令输出证据的问题。严重度按潜在影响，不代表已经发生线上事故。源码定位使用仓库相对路径与行号；行号以审计时工作区为准。

## CRITICAL

无本次证据足以确认的“生产数据已泄露/丢失”或启动即崩溃事故。以下高风险规则应尽快按生产安全缺陷处理，但尚未确认这些本地文件已部署。

## HIGH

| ID | 标题 / 模块 | 证据 | 观察到的行为 / 影响 | 预期 / 建议 | 验证状态 |
|---|---|---|---|---|---|
| PG-H01 | 用户资料文档读取暴露 FCM token（Firebase/隐私） | `firestore.rules:27-30`；`features/notifications/repositories/notification_repository.dart:45-50` | 规则允许所有认证用户读取任意用户文档；客户端在该文档存储 `fcmToken`。可能暴露推送 token 和其他私有字段 | 将私密 token 与公开 profile 分离，并将读写权限限定为本人/可信服务；先 emulator rules 测试，确认部署状态后再变更 | 本地规则确认；线上未验证 |
| PG-H02 | Firestore 多条规则授权过宽（数据授权） | `firestore.rules:32-49,81-95,107-110` | follower 子集及 follow_requests 任意认证读写；groups/communities/calls 任意认证读写。可伪造社交关系、修改他人资源或读取通话记录 | 逐 collection 绑定 owner/member/participant/admin；字段级约束，并写规则单测 | 本地规则确认；线上未验证 |
| PG-H03 | Stories viewer 列表可被任意认证用户改写 | `firestore.rules:101-104` | 规则仅限制受影响字段名为 `viewerUids`，未限制当前 uid 只能加入自身或只增不删 | 规则验证调用者 UID 与差异操作；覆盖恶意删除/替换测试 | 本地规则确认；线上未验证 |
| PG-H04 | Chat Storage 缺少会话成员授权 | `storage.rules:20-22`；聊天上传代码位于 `features/messaging/` | 任意认证用户可以读写所有 `chats/{conversationId}` 文件；私聊附件保密性/完整性不足 | 从可信 conversation 记录验证成员，按上传者与会话校验读写并限制文件类型/大小 | 本地规则确认；线上未验证 |
| PG-H05 | 信令房间未做成员/主持人授权 | `server/src/index.ts:89-126` | 已认证用户可提交任意 roomId 加入、广播 producer/mute 等；`room:end` 无 owner 检查 | 服务端查询或维护可信 room ACL；所有事件校验参与者与主持人角色 | 本地源码确认；未运行服务 |
| PG-H06 | 客户端包含固定 TURN 凭据和测试账号密码 | `lib/core/config/app_constants.dart:9-16,48-54` | 固定 TURN credential 与测试账号凭据可被客户端包提取；若可用会造成资源滥用/账号访问风险 | 移除客户端固定秘密，改用受保护服务端临时 credential；撤销/轮换已公开凭据并检查测试账号是否为真实有效账号（不在本审计尝试登录） | 源码确认；可利用性/线上状态未验证 |
| PG-H07 | Firestore 规则与客户端写路径/字段不一致 | `firestore.rules:14-24,57-65`；`features/posts/repositories/post_repository.dart`、reels/comments/settings repositories | 规则字段白名单与客户端计数字段命名不统一；规则缺失评论/Reels/feed preferences 等 collection 匹配，预计触发 permission-denied，关键互动功能可能失败 | 从 repository 构建完整数据契约矩阵，用 Emulator 验证每条 read/write/query；部署前先跑规则测试 | 静态对照确认；拒绝行为需 emulator 验证 |
| PG-H08 | 生产发布签名仍为 debug signing | `android/app/build.gradle.kts:37-42` | Release 构建显式使用 debug key，不符合正式上架签名/密钥管理 | 配置受保护发布签名与 CI secret，不将密钥入库 | 源码确认 |
| PG-H09 | 端到端加密模块实际为占位 | `features/encryption/services/encryption_service.dart`（实现处约 35-150 行） | 代码标称 E2EE，但密钥/加密实现为 mock 或直通，不能保护消息内容 | 不要向用户宣称 E2EE；在真实密码学设计与审查完成前禁用/改名该状态 | 源码确认 |
| PG-H10 | 测试因源码缺失方法无法编译 | `lib/features/posts/repositories/post_repository.dart:138-140,153,513-515` | 两处调用 `_normalizeSharedPostMap`；仅存在 `normalizeSharedPostMap`，导致依赖此仓库的测试文件加载失败 | 修复命名/调用契约后重新跑完整测试与 analyzer；本次严格未修复 | 本次 `flutter test --no-pub` 实证 |
| PG-H11 | 通话信令 TypeScript 在声明前使用 session | `server/src/signaling/call_signaling.ts:94-123` | Busy 分支在 `const session` 初始化之前访问 `session.state`；存在编译错误/运行错误风险 | 调整分支逻辑后运行 TS build/lint 与信令单测 | 静态代码确认；未运行 server build |

## MEDIUM

| ID | 标题 / 模块 | 证据 | 观察到的行为 / 影响 | 建议 | 验证状态 |
|---|---|---|---|---|---|
| PG-M01 | Widget test 缺少 CachedNetworkImage 导入 | `test/profile_screen_test.dart:1-9,101` | `CachedNetworkImage` 未定义，测试文件无法编译 | 补正确导入并重跑测试；本次未修改 | `flutter analyze` 与测试实证 |
| PG-M02 | Stories/Reels Storage 路径未匹配规则 | `storage.rules:5-23`；`features/stories/repositories/stories_repository.dart`、`features/reels/services/reel_service.dart` | 客户端使用 stories/reels 上传路径，本地规则未授权；上传可能被拒绝 | 路径、owner、大小/MIME 限制需按产品策略加规则并做 emulator 测试 | 静态对照确认 |
| PG-M03 | Follow/username 操作与规则所有权冲突 | `firestore.rules:37-55`；`features/followers/repositories/follow_repository.dart`；`features/profiles/repositories/profile_repository.dart:226-247` | follower/relation 双边写与审核/更新可能被拒；用户名规则无删除而 repository 删除旧 reservation | 定义可信服务或受限事务模型，规则测试覆盖 | 静态对照；运行结果未测 |
| PG-M04 | Firebase emulator 开关疑似未接入 | `lib/core/config/app_constants.dart:56-72`、`lib/main.dart:7-12` | 声明环境变量与端口，但入口直接初始化默认 options；代码搜索未找到 `useEmulator` 接线，调试可能连生产项目 | 确认并实测 emulator 模式，再运行任何测试账号/seed 操作 | 静态确认；未连接 emulator |
| PG-M05 | 两套 Firebase Options 指向不同配置 | `lib/firebase_options.dart:17-87`；`lib/core/config/firebase_options.dart` | 入口配置与另一份占位配置并存；未来误导入可能连错项目或初始化失败 | 统一配置来源并明确环境边界；审计期间不修改 | 本地文件确认 |
| PG-M06 | Linux 平台 Firebase 初始化不支持 | `lib/firebase_options.dart:31-35` | Linux 分支显式抛 UnsupportedError | 若 Linux 属于目标平台，配置并测试其 Firebase app；否则明确支持矩阵 | 源码确认 |
| PG-M07 | 旧导航字符串与现有路由不一致 | 旧 `screens/*.dart` 的 `/messages`、`/signup`、`/video-creation` 等；新路由见 `core/network/app_router.dart` | 若遗留页面仍被触发，相关操作可能找不到匹配路由；新旧同名屏幕也增加误用风险 | 做静态路由引用核对和 GoRouter widget smoke tests，移除或修复不达路径（本次不动源） | 静态确认；运行路径未验证 |
| PG-M08 | 报告的 analyzer/格式检查基线不干净 | `lib/`、`test/`；`analysis_options.yaml` | 本次格式只读检查报告 295/526 Dart 文件需格式化；限定范围 analyzer 共 2,628 项，以 lint/info 为主且退出码 1 | 分类 error/warning/info；采用分阶段质量门禁，避免把 lint 数量混同产品缺陷 | 命令实测 |
| PG-M09 | Functions 只有聊天推送/Story 清理代码可见 | `functions/index.js:41-120` | 点赞、关注、评论等通知事件没有在此文件中看到 server triggers；可能依赖客户端写通知 | 明确事件所有权，校验 actor/target 并避免客户端伪造；确认部署源码 | 本地代码观察，部署未知 |
| PG-M10 | 会话/用户数据删除策略不完整 | `features/authentication/repositories/auth_repository.dart:309-313` | 删除 Auth identity 的代码未同时清理或匿名化 profile、reservation、媒体和关系数据 | 定义隐私保留/删除策略，以可信后端协调级联清理 | 本地代码观察；是否另有后台处理未知 |
| PG-M11 | Android/iOS 原生媒体权限配置疑似不足 | `android/app/src/main/AndroidManifest.xml:1-45`；`ios/Runner/Info.plist:1-85`；`features/voice_calling/services/webrtc_service.dart` | 主 manifest 未见相机/麦克风声明，Info.plist 未见用途说明；涉及通话/录音的能力可能无法正常工作或无法上架 | 按实际插件/平台要求检查权限并在真机测试 | 配置静态观察；runtime 未验证 |
| PG-M12 | macOS Release entitlement 未见网络客户端授权 | `macos/Runner/Release.entitlements:4-7` | sandbox 配置列出但未看到 network client entitlement；Firebase 网络连接可能受限 | 对目标 macOS sandbox 构建验证 entitlement | 静态观察；未构建 macOS |
| PG-M13 | Feed/搜索/媒体分页与 mock 数据 | `features/feed/providers/feed_provider.dart`、`features/search/repositories/search_repository.dart`、`features/reels/cubits/reels_cubit.dart:84-104` | Following/group feed 分支存在 sample posts；搜索偏本地有限结果过滤；Reels 标注分页 TODO | 区分演示数据与线上状态，补分页与规模测试 | 静态观察 |
| PG-M14 | 云服务 collection 与索引要求未经核验 | 多个 repository 查询 + `firebase.json` | 本地未提供本次可验证的完整线上索引/部署配置，复杂 query 可能需复合索引 | 在 Emulator 和 staging 查询中验证 index 与 permission | BLOCKED（外部状态未知） |
| PG-M15 | Web manifest 保留模板品牌信息 | `web/manifest.json:6-9` | 默认 Flutter 蓝色和 “A new Flutter project.” | 发布前核对品牌、主题色和 PWA 描述 | 源码确认 |

## LOW / INFORMATIONAL

| ID | 标题 | 证据 | 影响与建议 |
|---|---|---|---|
| PG-L01 | 文档与现有结构过时 | `README.md:5-29,31-73` 与实际 `lib/features/`、Firebase 入口不同 | 新维护者按 README 会误解入口、架构与示例数据来源；更新文档前应先修复事实基线 |
| PG-L02 | 资源目录为空 | `assets/images/`、`assets/icons/` 仅 `.gitkeep` | 若 UI 预期本地资源，可能缺图；逐项运行验证 |
| PG-L03 | 新旧架构及状态管理混用 | `lib/screens/`、`lib/features/`；Riverpod 与 Bloc/Cubit 同时依赖 | 增加认知/维护成本；不主张在审计阶段大范围重构 |
| PG-L04 | shadcn_ui 约束为 0.0.0，js 依赖已弃用 | `pubspec.yaml:39-40`；`.artifacts` 历史 pub log | 核对是否实际使用及替代方案；本审计未升级/改依赖 |
| PG-I01 | emulator、真实 Firebase 与后台部署不可由本地推断 | `firebase.json` 和本地源 | staging/console 检查应在授权环境完成，不能标记为已验证 |
| PG-I02 | UI 参考视觉匹配未验证 | `crosscheck/` 114 图，本会话无法视觉读取 | 获取视觉可读输入并实际运行截图之后重新评估，不能臆测偏差 |

## 测试结果明细

- Flutter/Dart：Flutter 3.41.4，Dart 3.11.1。
- `flutter test --no-pub`：16 项成功；4 个测试文件因编译/加载错误失败（包含同一仓库错误导致的多文件失败，且资料测试另有未定义符号），不是 4 个已执行断言失败。
- `flutter analyze --no-pub lib test`：2,628 条 issue 输出，包含至少一个编译级错误；大多数是 info/lint。不能把静态诊断条数当作 crash 数量。
- `dart format --output=none --set-exit-if-changed lib test`：295/526 文件报告格式差异；只读模式，无源码写回。
- `flutter pub get`、Rules emulator tests、build 与设备 UI 验证未运行。

## 未确认事项

本地规则是否已经部署、生产是否正在使用这些配置、实际数据是否暴露、TURN/test account 凭据是否可用、具体 query 是否失败、线上索引/FCM/Functions 是否配置均未验证。报告中的安全发现基于可见规则/代码，建议在授权 staging/emulator 环境先复现，不要在生产环境做破坏性测试。
