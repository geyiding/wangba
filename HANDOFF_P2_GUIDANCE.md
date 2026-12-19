# 二阶段右下角内容引导（非广告）交接文档

> 交接时间：2026-12-19
> 分支：`main`；基线提交：`c9c82d7`（本文件与当前未完成的 WIP 代码一并提交）
> 项目：单机 UrhoX Lua 游戏；`.project/settings.json` 中 `@runtime.multiplayer.enabled = false`
>
> **重要：当前 WIP 尚未通过最终 LSP/构建/实机验证，不要直接发布。先修复下方“必须处理的问题”再跑官方构建。**

## 一、这次任务的完整目标

用户原始需求（按时间顺序）：

1. 进入第二阶段时增加全屏接班插画 + 对话式转场，增加仪式感。（较早完成，已有资源和逻辑，见“已完成/基线”）
2. 员工招聘效果要明显；第二阶段需求不要全靠玩家手动点；修复奇案结案后仍出现奇案提示的问题。（部分在基线，需回归确认）
3. 重做导航图标：带背景图标，从九宫格图集裁剪，不逐个生成透明图。（已有 `assets/Textures/ui_hd/icons/nav_sheet/nav_0.png`–`nav_8.png`）
4. 修复 TapTap 资源错误：`cafe/settings.jpg`、`cafe/campaign.jpg` 不存在。（已替换为真实存在的 nav_sheet 图标）
5. **当前正在做但未完成**：让二阶段像第一阶段一样，右下角频繁弹出内容引导；广告约每 5 分钟一次，其余为内容提醒。玩家希望“一半可以自己研究，一半懒得研究就点右下角弹出的东西”。
6. 用户查看截图后的进一步反馈（**本轮 WIP 的直接来源**）：
   - 截图 1/2：画面没有需要处理的东西，但设置按钮有红点。经查红点是 `UpdateNotes.HasUnread`（更新公告未读）误挂在“设置”上。二阶段已有独立“公告”按钮，红点应移到“公告”，打开公告后消失，设置按钮不再带红点。
   - 截图 3/4：点开右下角弹窗后仍然要玩家自己研究/做策略选择（如看到员工管理界面只显示“解聘”，不知道要干嘛），用户不满意。用户明确要求：**右下角弹出的东西应是无脑的一句话确认，例如“要不要补货/收款”，点开只做“是/确定”或“暂不”，不要把调价、用人、调查等策略操作伪装成右下角提醒让玩家猜。** 策略操作留在主界面菜单由玩家主动研究。
   - 因此本轮把旧的 `CafeGuidance` 通用“去查看某功能”卡片，改成直接给明确花费/收益的动作卡，如开门、领取签到、一键收款、处理投诉、明日备货、首日聘用员工。

## 二、当前 WIP 改动文件与职责

相对 `c9c82d7` 的未提交改动（已全部在此交接提交中）：

| 文件 | 状态/作用 |
|---|---|
| `scripts/phase2/CafeGuidance.lua` | **已重写（约 163 行）**。`Make(s, sequence, seen)` 根据阶段生成单步动作卡；`Resolve(s, guide, rng)` 执行动作。动作：`prep` 首日聘用员工 / 开门营业；`report` 确认收账下一天；`running` 每日签到、一键收款、处理投诉、明日备货。旧版通用 `route` 卡片已删除。 |
| `scripts/main.lua`（约 1757–1825 行） | 在原有 Phase 1 弹窗、广告和 P2 广告处理之后增加/替换 P2 内容提示调度：每日首次重置 `p2NudgeSeen`；无弹窗/队列/广告时计时；调用 `CafeGuidance.Make`，`CornerPopupOverlay.Enqueue` 入队；`onOpen` 执行 `CafeGuidance.Resolve`；`onDismiss` 标记已看过。 |
| `scripts/phase2/CafeSim.lua` | 新增 `CafeSim.RestockQuote(s)` 返回是否可支付、9 折总价、需补品类数、是否全品类；`RestockAll` 改为使用报价（**当前有严重回归，见下文**）；`ResolveComplaint(s, idx, expectedTitle)` 增加可选标题校验。`StartDay` 自动补货块缩进有变化，需格式化确认无语义变化。 |
| `scripts/core/State.lua` | `State.runtime` 移除 `pendingP2Nudge` / `p2NudgeIndex` / `lastP2NudgeAt`，新增 `p2NudgeDay`、`p2NudgeSeen`；`State.ClearRuntime` 同步重置。运行时字段不持久化。 |
| `scripts/ui/CornerPopupOverlay.lua` | `hint` 类型默认按钮文案从“看看/自己研究”改为“确定/暂不”；`presentPayload` 中 `btnOpen` 支持 `payload.openVariant or ks.openVar`。`hint` 类型原本已存在，未新增渲染分支。 |
| `scripts/ui/HudP2.lua` | “公告”按钮改为显示红点 `refs.noticeDot`，红点跟随 `UpdateNotes.HasUnread`；设置按钮红点固定隐藏。 |
| `scripts/ui/ModalRouter.lua` | `OpenStaff` 的员工详情从 `fx` 改放 `desc`，试图展示职责/能力/预计净收益/员工效果说明（以改善截图 4 只有“解聘”难以理解的问题）。**尚未做界面验收，存在布局裁切风险。** |

当前已存在/后续需回归的较早成果（不要无谓重做，先查看代码）：

- 二阶段转场全屏插画：`assets/image/phase2_transition_cg_20261219083712.png` 及 `main.lua` 转场逻辑。
- 员工自动处理需求：`CafeSim.GetStaffBenefits`、`CanStaffResolveNeed`、`AutoResolveStaffNeeds`（基线中已有）。
- 奇案跨日去重/记录：`CafeMystery.Generate` 的 `mysteryHistory`、`State` 迁移字段（基线已有）。
- 缺失资源修复：`HudP1.lua`、`HudP2.lua` 改为真实存在的 `nav_sheet/nav_8.png`、`nav_sheet/nav_3.png`；九宫格导航图标已存在。

## 三、必须处理的问题（按优先级）

### P0：阻断正确性

1. **`CafeSim.RestockAll` 扣钱但没加库存**
   - 位置：`scripts/phase2/CafeSim.lua` 约 411–440 行。
   - 现状：构造 `needList` 计算总价后，执行 `s.cash = s.cash - discCost` 和 `costStock`，但**没有把 `g.batch` 加回 `p2.barStock[g.key]`**。
   - 原因：本轮编辑中误删了原来增加库存的循环。必须恢复：
     ```lua
     for _, g in ipairs(needList) do
         p2.barStock[g.key] = (p2.barStock[g.key] or 0) + g.batch
     end
     ```
     （放在扣款成功之后；确保与 `RestockQuote` 同样的 `needList` 口径，不要扣两次钱或按错误计算。）
   - 影响：右下角“明日备货”、主界面“一键补齐”、`StartDay` 自动补货都会扣款不加货。

2. **`main.lua` 的 `onOpen` 有重复局部变量**
   - 位置：`scripts/main.lua` 约 1786–1787 行，连续两行 `local latest = GameEngine.state`。
   - LSP 报 `redefined-local`（warning）；dev harness 可接受语法但必须删除一行。

3. **`CafeGuidance.lua` 签到奖励索引触发 LSP Error**
   - 位置：`scripts/phase2/CafeGuidance.lua` 约 58 行：`P2Data.CHECKIN_REWARDS[streak]`。
   - `P2Data.CHECKIN_REWARDS` 是数组（每项有 `day` 字段，1..7），LSP 对动态 `streak` 索引报 severity 1 `undefined-field`。需改为类型安全的查找（例如按 `entry.day == streak` 找条目、或加明确的类型声明/本地类型），不要留下 Error。
   - 同时检查文案：`reward.rep` 第 7 天是 0.08，当前字符串硬编码“口碑+0.05★”；应按 `reward.rep` 格式化。

4. **投诉动作的“伪造投诉”回退逻辑是错误行为**
   - 位置：
     - `scripts/main.lua` 约 1789–1808 行 `onOpen` 的 `resolve_complaint` 专用分支：找不到对应投诉时会临时往 `latest.p2.daily.complaints` 塞一条记录；
     - `scripts/phase2/CafeGuidance.lua` 约 143–156 行 `Resolve` 里也有同样回退。
   - 这会允许过期提醒凭空创建投诉并扣款，或留下已追加但未处理的脏记录。应删除两处“自动补一条”的代码；只处理当前真实存在的投诉。若传入的 guide 已过期（投诉已消失/标题不匹配），应安全返回 false，并且不要在失败时把它标成已确认（或让调度器重新评估）。
   - `main.lua` 的 `onOpen` 没必要保留复杂的投诉预处理，直接调用 `CafeGuidance.Resolve` 比较清晰。

### P1：体验/一致性/尚未验收

5. **员工管理详情布局与信息**
   - `scripts/ui/ModalRouter.lua` `OpenStaff`：旧代码把 `fx` 塞进 `fxTxt`，现在改成 `desc = 详情多行 + 员工效果说明`、移除了 `fx`。
   - 需查看 `ModalGrid.lua`：选中项详情区域固定高度约 96px（`UI.Column height=300` 下方、`detTag/detDesc`），多行文本可能裁切；员工卡片列表/选中标签可能因 `fx` 为空而缺失关键信息。按实际截图修正：保证每名员工卡、选中详情、按钮（已聘用显示“解除雇用”，未聘用显示“聘用/免费上岗”）清晰不重叠。还要确认解除雇用前的提示/误触保护，不要只显示“解聘”让玩家困惑。

6. **提示动作失败后的“已读”状态**
   - `main.lua` 的 `onOpen` 一开始就调用 `markGuideSeen()`，如果因为现金不足、状态已变化导致 `Resolve` 失败，该卡片本日将不再出现。明确期望：失败时不标记 seen（或重置对应 key），并给出 toast/刷新 HUD。

7. **提示频率与广告节奏**
   - `main.lua` 中内容提示：无弹窗时 `p2NudgeCooldown` 初始 12 秒递减，卡片 `duration=22`，入队时设 `cooldownAfter` 至少 28 秒；因为 `popupReady` 在卡片打开和全局 6 秒冷却期间为 false，实际提醒间隔约为卡片时长 22s + 6s + 再次 28s 才轮到下一次，可能显著长于用户期待。需实测并按用户“像第一阶段一样频繁、广告约每 5 分钟一次”调参。
   - 现有广告维持 `CornerAds.AD_COOLDOWN_SEC = 300.0`（`scripts/phase1/CornerAds.lua`），**没有计划也不要改广告频率**；确认内容提示不会挤掉/覆盖广告或造成队列积压。

8. **补齐前请核对 `CafeGuidance` 语义**
   - `Make` 中 `seen` 只在点击/关闭时写入，轮换用 `p2NudgeIndex`；当所有当前可行动作均已 seen 时 `Make` 返回 nil，`main.lua` 会清空 `seen` 并重试一次。确认这是否符合预期（同一动作不要在未完成后立刻重复轰炸，也不要永久不出现）。
   - `first_staff` 的条件 `activeStaff == 0`、收益比较和费用计算依赖 `State.EstimateP2DailyNet(s, { hireId = candidate.id })`；请核实 `EstimateP2DailyNet` 支持 `hireId` override，并验证现金不足/已聘/免费留任（`suwanqingRetained`）分支。
   - `checkin` 的 `CanClaimCheckinToday` 与 `ClaimCheckin` 使用真实日期/状态；核对跨天和同一天重复提示。
   - `collect_cash` 的 `id` 条件 `id <= day*10000 + minute*10` 只是本轮临时防过期判断，请核对 `CafeSim.StepHour` 的气泡 id 生成规则（`s.day*1000 + hr*10 + ...`，实际 id 与 minute 的换算可能不匹配！）并改为按 `bubble.kind == "coin"` 的实际当前气泡匹配，不要用猜的数值比较。
   - `resolve_complaint`、`restock`、`hire_staff` 等动作后 `SaveService.MarkDirty` 与 HUD refresh 是否都触发。

9. **设置红点修复回归验证**
   - `HudP2.Refresh` 里设置红点固定隐藏、公告红点显示未读；需验证：
     - P2 初始有未读更新时，公告有红点、设置无红点；
     - 点击公告（`SystemModals.OpenUpdateNotes`）后 `UpdateNotes.MarkRead` 生效，公告红点消失；
     - 设置仍可正常打开，P1 设置/公告红点逻辑不被破坏。

10. **代码格式与冗余**
    - `CafeSim.StartDay` 自动补货块的缩进在 diff 中不一致（语义可能相同），整理；
    - `State.ClearRuntime` 内 `pendingCornerAd`/`pendingOfflineReport` 的排列看起来是调整了顺序，确认只留一处赋 nil；
    - `CornerPopupOverlay.presentPayload` 新增 `payload.openVariant or ks.openVar`，确认 `CafeGuidance.make` 未传 `openVariant` 时仍使用 cyan 默认即可，是否真需要该字段，或删除未用扩展。

## 四、已执行/未执行的验证

- 最近一次**成功构建是在本轮 WIP 之前**，仅证明旧版可用；当前未提交改动（以及本交接提交）**没有在最终修改后跑构建**。
- 当前已跑的只读检查：
  - `git diff --check` 通过（无空白错误）。
  - `lua_lsp_client`（EmmyLua）：
    - `scripts/main.lua` 仍有大量既有 warning/Error；与本轮相关的新问题是 duplicate `local latest`（line ~1787），另外 line 660 等旧问题不是本轮引入。
    - `scripts/phase2/CafeGuidance.lua` 有 severity 1 `undefined-field [streak]`（line ~58）。
    - `CafeSim.lua`、`HudP2.lua`、`ModalRouter.lua` 的最后版 LSP 还没单独跑。
- 尚未做：官方 MCP build、实机/截图、validators、对 `RestockAll` 行为测试、完整存档迁移/云存档回归。

## 五、下一步建议顺序（给接手模型）

1. 先修 P0：
   - 恢复 `RestockAll` 增加库存循环；
   - 删 `main.lua` 重复 `local latest`；
   - 修 `CafeGuidance` 签到索引 LSP Error + reward.rep 文案；
   - 清除两处“伪造投诉”逻辑，简化 `main.lua` 的 `onOpen` 为调用 `CafeGuidance.Resolve`。
2. 审查并修正 P1：
   - `collect_cash` 的实际气泡 id/引用匹配；
   - 失败不标 seen、提示节奏和广告 300 秒不冲突；
   - `ModalRouter.OpenStaff` UI 在 `ModalGrid` 固定高度下的显示；
   - 确认 `EstimateP2DailyNet` 的 `hireId` override；
   - 清理 `CafeSim.StartDay` 缩进和冗余 `RestockQuote`/`RestockAll` 结构。
3. 对修改文件逐个跑 `mcp__sce-urhox__lua_lsp_client` 的 `textDocument/diagnostic`，确认新增代码无 severity 1 Error（注意 `main.lua` 有历史既有诊断，区分）。按仓库约束，任何修改后调用官方 **`mcp__sce-urhox__build`**（entry `main.lua`，单机），不要手写构建脚本，绝不要写入 `/workspace/dist/`。
4. 在预览/实机验证：
   - 设置/公告红点；
   - P2 开门准备、首日聘用、营业中（签到、一键收款、真实投诉、补货、自动补货员工）、日报下一天；
   - 卡片文字必须是“一件事+花费/收益”的简单确认，按钮“确定/暂不”，不能再出现“自己研究/看看/去调价格”等引导玩家研究的文案；
   - 广告仍约每 300 秒一次；
   - 旧存档迁移、`p2NudgeSeen` runtime 重置正常。
5. 完成后清理调试日志、如需要补测试并更新本交接文档或删除交接文件。

## 六、关键项目约束（不要遗漏）

- 单机项目；入口 `scripts/main.lua`；UI 使用 `urhox-libs/UI`；资源路径从资源根写起（`Textures/...`）。
- 改 Lua 后必须构建；构建用 `mcp__sce-urhox__build`，**禁止**改 `/workspace/dist/`，禁止手写构建脚本。
- 第一交付/排错时可用 `print`，但稳定后清理；不要用未验证的 `print` 猜测。
- 运行时状态在 `State.runtime`，`State.ClearRuntime` 会清空；持久状态在 `state.p2` 等，新增持久字段要同时考虑迁移和存档。
- `CornerPopupOverlay` 全局 6 秒冷却；广告由 `CornerAds` 管理，P2 广告 `PickEligibleP2Offer` 与 `pendingCornerAd` 逻辑不要破坏。
- Git：分支 `main`，origin `https://github.com/geyiding/wangba.git`。本交接提交包含 WIP，接手后继续在 worktree 修改即可。

## 七、当前 Git 状态

- `main` 基线：`c9c82d7 [1797679019533] sync at 2026/12/19 19:16:59`
- 修改文件：`scripts/core/State.lua`、`scripts/main.lua`、`scripts/phase2/CafeGuidance.lua`、`scripts/phase2/CafeSim.lua`、`scripts/ui/CornerPopupOverlay.lua`、`scripts/ui/HudP2.lua`、`scripts/ui/ModalRouter.lua`
- 新增本交接文档：`HANDOFF_P2_GUIDANCE.md`
