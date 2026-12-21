-- ModalNav: 通用弹窗返回栈。
--   * 父弹窗跳子界面前用 Navigate(closeParent, restoreParent, openChild, tag) 记录返回点；
--   * 子界面标题栏的「‹ 返回」（CreateBackButton 创建）关闭当前并恢复上一层；
--   * 用户直接点 × / 空白处关闭弹窗时 Clear() 清空历史，避免出现幽灵返回。
--   * Back/Navigate 过程中抑制 Clear，防止关闭/恢复动作误清空栈。
local UI = require("urhox-libs/UI")
local UITheme = require("ui/UITheme")
local Audio = require("core/AudioService")

local ModalNav = {}

local stack_ = {}
local backButtons_ = {}
local suppressClear_ = false
local restoring_ = false

local function syncBackButtons()
    local hasStack = #stack_ > 0
    for i = 1, #backButtons_ do
        local entry = backButtons_[i]
        if entry and entry.btn and entry.btn.SetVisible then
            entry.btn:SetVisible(entry.always or hasStack)
        end
    end
end

local function trim()
    if #stack_ > 12 then table.remove(stack_, 1) end
end

function ModalNav.HasBack()
    return #stack_ > 0
end

function ModalNav.Depth()
    return #stack_
end

function ModalNav.Top()
    return stack_[#stack_]
end

function ModalNav.Clear()
    if suppressClear_ or restoring_ then return end
    if #stack_ == 0 then return end
    stack_ = {}
    syncBackButtons()
end

-- 无条件清空（测试/回到标题/重开新档/睡觉过场等栈失效场景）。
function ModalNav.Reset()
    suppressClear_ = false
    restoring_ = false
    stack_ = {}
    syncBackButtons()
end

function ModalNav.Push(restore, tag)
    if not restore then return end
    if tag then
        for i = #stack_, 1, -1 do
            if stack_[i].tag == tag then table.remove(stack_, i) end
        end
    end
    stack_[#stack_ + 1] = { fn = restore, tag = tag }
    trim()
    syncBackButtons()
end

-- 当前弹窗内创建「‹ 返回」按钮。opts.always=true 常显（无栈时点击=直接关闭当前界面）。
-- closeCurrentFn 返回 false 可阻止返回（如比赛直播中禁止退出）。
function ModalNav.CreateBackButton(closeCurrentFn, opts)
    opts = opts or {}
    local btn = UITheme.Button {
        id = opts.id or "modalNavBack",
        text = opts.text or "‹ 返回",
        variant = opts.variant or "slate",
        accent = opts.accent or "cyan",
        width = opts.width or 56,
        height = opts.height or 26,
        fontSize = opts.fontSize or 11,
        paddingHorizontal = opts.paddingHorizontal or 2,
        flexShrink = 0,
        onClick = function()
            Audio.Play("wb_click")
            ModalNav.Back(closeCurrentFn)
        end,
    }
    btn:SetVisible(opts.always == true)
    backButtons_[#backButtons_ + 1] = { btn = btn, always = opts.always == true }
    return btn
end

-- 关闭当前界面，再恢复上一层。closeCurrentFn 返回 false 时中止且不弹栈。
-- 栈为空时退化为直接关闭当前界面（从主界面进入的弹窗也永远有「‹ 返回」可用）。
function ModalNav.Back(closeCurrentFn)
    if #stack_ == 0 then
        local ok, closed = pcall(function()
            if closeCurrentFn then return closeCurrentFn() end
            return true
        end)
        if not ok then
            error(closed)
        end
        if closeCurrentFn and closed == false then
            return false
        end
        syncBackButtons()
        return true
    end
    local entry = stack_[#stack_]
    restoring_ = true
    local ok, closed = pcall(function()
        if closeCurrentFn then return closeCurrentFn() end
        return true
    end)
    if not ok then
        restoring_ = false
        error(closed)
    end
    if closeCurrentFn and closed == false then
        restoring_ = false
        return false
    end
    for i = #stack_, 1, -1 do
        if stack_[i] == entry then table.remove(stack_, i) break end
    end
    local rok, rerr = pcall(entry.fn)
    restoring_ = false
    if not rok then error(rerr) end
    syncBackButtons()
    return true
end

-- 父界面跳子界面：closeCurrentFn 关闭父；restore(+tag) 记录如何重开父；openChildFn 打开子界面。
function ModalNav.Navigate(closeCurrentFn, restore, openChildFn, tag)
    suppressClear_ = true
    local ok, err = pcall(function()
        if closeCurrentFn then closeCurrentFn() end
        if restore then
            if tag then
                for i = #stack_, 1, -1 do
                    if stack_[i].tag == tag then table.remove(stack_, i) end
                end
            end
            stack_[#stack_ + 1] = { fn = restore, tag = tag }
            trim()
        end
        if openChildFn then openChildFn() end
    end)
    suppressClear_ = false
    if not ok then error(err) end
    syncBackButtons()
end

-- 兼容别名。
ModalNav.CloseAndPush = ModalNav.Navigate

return ModalNav
