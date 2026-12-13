# Postgram 推荐开发路线图

基于 2026-11-27 本地只读审计。此路线图不表示本次已实施修复；所有任务均需先在安全的本地或 staging 环境执行，不要直接对生产规则/数据试错。

## Phase 1：Critical fixes / 发布阻塞与安全边界

| ID | 任务 | 优先级 | 相关文件/模块 | 依赖 | 预期结果 | 验收标准 |
|---|---|---|---|---|---|---|
| R1-01 | 修复测试加载级编译问题 | P0 | `lib/features/posts/repositories/post_repository.dart`、`test/profile_screen_test.dart` | 无 | 基础测试套件可加载 | `flutter test --no-pub` 中所有测试文件加载成功；失败仅为可解释的断言 |
| R1-02 | 收敛高风险 Firestore/Storage 访问控制 | P0 | `firestore.rules`、`storage.rules`、Firestore Rules 单测 | 明确用户/成员/参与者/管理员数据契约 | 私有资料、关系、聊天附件、群组/社区/通话有最小权限 | Emulator Rules Unit Tests 覆盖本人、非本人、未登录及越权操作；期望权限全通过 |
| R1-03 | 从客户端清除长期 TURN 与测试账号固定凭据 | P0 | `lib/core/config/app_constants.dart`、TURN 服务 | 先确认相关凭据是否真实使用并准备轮换 | 客户端不含可复用 TURN 密钥/测试账号密码 | 打包/源码扫描无固定秘密；TURN 临时凭据按 uid 生成并过期；测试账号隔离 |
| R1-04 | 为信令房间和事件实现服务端授权 | P0 | `server/src/index.ts`、`server/src/signaling/`、room 数据模型 | 定义可信房间成员与主持人数据 | 任意已认证用户不能探测/控制不属于自己的房间 | 未授权 join、mute、producer、room:end 被拒；授权成员流程通过；自动化测试覆盖 |
| R1-05 | 明确 E2EE 产品声明和真实加密边界 | P0 | `features/encryption/`、消息 UI | 密码学设计与安全审查 | mock 不再被描述为端到端保护 | 安全审查确认真实密钥交换/加密/验证实现；否则 UI 不宣称 E2EE |

## Phase 2：High-priority functionality / 核心功能闭环

| ID | 任务 | 优先级 | 相关文件/模块 | 依赖 | 预期结果 | 验收标准 |
|---|---|---|---|---|---|---|
| R2-01 | 建立客户端数据契约与 Rules 对照 | P1 | 所有 repositories、`firestore.rules`、`storage.rules` | R1-02 | collection/path/字段/所有权清单一致 | 每个 read/write/query 有规则测试和 repository 测试；无未覆盖生产路径 |
| R2-02 | 完成 Follow、用户名预约与关系维护流程 | P1 | `features/followers/`、`features/profiles/`、规则 | R2-01 | 请求、接受、拒绝、取消、旧用户名释放行为可靠 | emulator 两个以上用户测试全部允许/拒绝符合产品定义，无伪造计数 |
| R2-03 | 去除核心 Feed 的演示数据并实现分页 | P1 | `features/feed/providers/`、repositories | R2-01 | Following/Groups/For You 有明确后端数据来源 | 空态、加载、错误、分页去重均通过 repository/widget tests |
| R2-04 | 完成 Stories/Reels 媒体存储闭环 | P1 | `features/stories/`、`features/reels/`、Storage rules | R1-02 | 上传、播放、过期/清理遵循可访问权限 | staging/emulator 验证所有者、观众与无权用户边界；无权限和失败态可见 |
| R2-05 | 完成评论、投票、保存/分享与通知真实写入 | P1 | `features/posts/`、`comments/`、`polls/`、`notifications/` | R2-01 | UI 操作对 Firestore 数据有一致持久化 | 对帖子作者/互动用户做完整端到端断言，并验证重复操作幂等 |
| R2-06 | 制定账户删除与个人数据删除策略 | P1 | `features/authentication/`、后端 Functions | 产品隐私策略 | Auth、用户资料、用户名、媒体与关系按政策清理或匿名化 | staging 删除测试证明无未处理数据；失败可重试并有审计日志 |

## Phase 3：UI 与设计纠正

| ID | 任务 | 优先级 | 相关文件/模块 | 依赖 | 预期结果 | 验收标准 |
|---|---|---|---|---|---|---|
| R3-01 | 建立参考图逐张映射和实际截图回归 | P1 | `crosscheck/`、`features/**/screens/`、UI 测试 | 可视觉读取参考图片、运行设备 | 每张参考图标注屏幕/路由/状态；可复现对照 | 114 张均有判定或说明；同分辨率截图与人工检查证据保存 |
| R3-02 | 梳理并处理重复/遗留 UI 屏幕 | P2 | `lib/screens/`、`lib/features/`、`core/network/app_router.dart` | 路由引用核对 | 每个可达路由映射到唯一预期屏幕 | 路由 smoke test 全通过；无失效跳转或意外旧实现 |
| R3-03 | 验证明暗主题与响应式视口 | P2 | `core/theme/`、`ResponsiveShell`、页面组件 | R3-01 | 手机/平板/桌面及 dark/light 关键页面行为一致 | 代表性页面至少覆盖窄屏/宽屏及两主题截图，并人工确认无溢出 |
| R3-04 | 补齐品牌资源与 Web manifest | P2 | `assets/`、`web/manifest.json` | 品牌资源确认 | PWA 元数据与真实品牌一致，引用资源有效 | 图标、名称、主题色在浏览器安装/启动页面核验 |

## Phase 4：Firebase 与后端完整性

| ID | 任务 | 优先级 | 相关文件/模块 | 依赖 | 预期结果 | 验收标准 |
|---|---|---|---|---|---|---|
| R4-01 | 建立并验证 Emulator-only 环境开关 | P1 | `main.dart`、Firebase 初始化配置、`firebase.json` | 单独 demo project/本地环境 | debug/test 不会意外连生产 | 启动日志或测试探针证明 Auth/Firestore/Storage 全连本地端口；生产 endpoint 被拒绝 |
| R4-02 | 补齐索引与规则自动化测试 | P1 | Firebase config、repositories、CI | R2-01、R4-01 | 所有受保护查询在模拟器按角色通过 | CI 使用 Emulator 复现主要 queries/rules；所需复合索引纳入版本控制 |
| R4-03 | 验证/接通 Functions、FCM 与通知点击流程 | P2 | `functions/`、`features/notifications/`、各平台配置 | R4-01 | 消息推送、失效 token 清理、点击路由可复现 | Emulator/staging 触发消息事件，Android/iOS/Web 各平台得到正确目标路由 |
| R4-04 | 明确客户端平台配置与支持矩阵 | P2 | Firebase Options、Android/iOS/macOS/Linux 配置 | 平台决策 | 每个宣称支持的平台可初始化并具备所需权限 | 目标平台构建成功且 Auth/网络/媒体权限手工 smoke test 通过 |

## Phase 5：性能与安全加固

| ID | 任务 | 优先级 | 相关文件/模块 | 依赖 | 预期结果 | 验收标准 |
|---|---|---|---|---|---|---|
| R5-01 | 对 feed/search/chat/list 进行分页与读量审计 | P2 | repositories 与 providers | R2-03 | 大量数据下查询有界、可预测 | 记录页面大小/查询数，滚动测试无重复项、无限读或 UI 卡顿 |
| R5-02 | 对图片/视频/音频上传增加边界校验 | P1 | Storage rules、媒体 services、创建页面 | R1-02 | 不接受超限或不支持媒体；访问符合 owner/member 规则 | MIME/大小/越权测试覆盖；拒绝时 UI 可恢复并提示 |
| R5-03 | 收紧 signaling CORS、速率限制和 room 生命周期 | P1 | `server/src/index.ts`、部署配置 | R1-04 | 仅允许期望 origin/角色；速率限制不因连接删除而失效 | 安全测试验证跨源策略、滥用阈值、用户多连接与清理语义 |
| R5-04 | 外部审查平台权限、签名与机密管理 | P1 | Android Gradle、iOS/macOS entitlement、CI | 发布目标确定 | Release 不再使用 debug 签名，权限用途透明 | Release build 使用正式受控签名；相机/麦克风权限在真机确认 |

## Phase 6：测试与生产准备

| ID | 任务 | 优先级 | 相关文件/模块 | 依赖 | 预期结果 | 验收标准 |
|---|---|---|---|---|---|---|
| R6-01 | 建立 CI 质量门禁 | P1 | pubspec、analysis options、CI workflows | R1-01 | format/analyze/test/build 结果可复现 | CI 对目标平台执行 format check、analyze、unit/widget/rules tests；零 error |
| R6-02 | 扩展路由、认证与核心用户流测试 | P1 | `test/`、GoRouter、auth/feed/posts | R1-01、R4-01 | 注册到发帖、互动、个人页的关键旅程可回归 | 覆盖登录态/匿名/未登录、错误态、返回导航和 deep link |
| R6-03 | 执行 staging 多平台发布候选验收 | P1 | Android/iOS/Web（及实际支持平台） | 上述 P0/P1 完成 | 具备发布前证据与回滚准备 | staging 安装、登录、媒体、通知、权限、性能、规则全项签核；不以源码存在代替验收 |
| R6-04 | 更新技术文档并记录已验证状态 | P2 | README、ARCHITECTURE、部署/安全文档 | 主要路线完成 | 文档反映实际入口、平台、数据契约和限制 | 按命令/部署产物逐项复验文档声明；标注更新时间与环境 |

## 推荐实施顺序

1. 先解决 R1-01，使测试反馈可靠；并将本地数据与线上 Firebase 隔离后再验证。
2. 紧接着处理 R1-02、R1-03、R1-04、R1-05；在规则和信令安全未收敛前，不建议公开部署或开启 E2EE/通话承诺。
3. 再按 R2 数据闭环补齐核心 Feed、社交互动和媒体流程。
4. 获取视觉读取条件后完成 R3；本次 UI 匹配百分比保持未计算。
5. 建立 emulator/staging + CI，最后再做目标平台发布检查。
