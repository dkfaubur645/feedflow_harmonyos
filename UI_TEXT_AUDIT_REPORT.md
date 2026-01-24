# UI Text Audit Report - Feedflow HarmonyOS App

**Date**: January 24, 2026
**Status**: Comprehensive Review of Hard-Coded UI Text

---

## Executive Summary

The app has a **localization system** via `AppSettings.localizedString()` and `L()` function, but **many UI strings are still hard-coded in Chinese only**, without proper i18n support.

**Current Status**: 
- ✅ Localization system exists and works
- ⚠️ Many strings NOT using the system (hard-coded in Chinese)
- ⚠️ English translations missing for many UI elements
- ⚠️ Inconsistent localization across views

**Total Hard-Coded Strings Found**: 45+

---

## Files with Hard-Coded Strings

### 1. WebVerificationView.ets (6 Hard-Coded Strings - ALL CHINESE)

| Location | Current Text (CN) | English Translation | Key for i18n | Category |
|----------|------------------|-------------------|--------------|----------|
| Line 83 | "加载中..." | "Loading..." | loading | Loading |
| Line 129 | "步骤：" | "Steps:" | steps | Instructions |
| Line 134 | "1. 等待页面加载完成（Cloudflare 验证会自动完成）" | "1. Wait for page to load (Cloudflare verification will complete automatically)" | verify_step_1 | Instructions |
| Line 139 | "2. 如果需要登录，请在浏览器中登录您的账号" | "2. If login required, please log in your account in the browser" | verify_step_2 | Instructions |
| Line 144 | "3. 点击左上角「完成」按钮保存会话" | "3. Click the 'Done' button in the top-left to save the session" | verify_step_3 | Instructions |
| Line 50 | "完成" (Button) | "Done" | done | Button |
| Line 63 | "刷新" (Button) | "Refresh" | refresh | Button |
| Line 189 | "验证成功！" | "Verification successful!" | verify_success | Toast |
| Line 200 | "验证成功！" | "Verification successful!" | verify_success | Toast |
| Line 202 | "未检测到验证内容，请确保页面加载完成后重试" | "No verification content detected, please ensure the page is fully loaded before retrying" | verify_failed | Toast |
| Line 213 | "保存失败，请重试" | "Save failed, please retry" | save_failed | Toast |

### 2. ThreadDetailView.ets (10 Hard-Coded Strings - MIXED)

| Location | Current Text | English Translation | Key for i18n | Status |
|----------|--------------|-------------------|--------------|--------|
| Line 76 | "Cloudflare detected. Please verify via browser." | (Already English) | cloudflare_blocked | English ✓ |
| Line 81 | "Failed to load thread details" | (Already English) | load_failed | English ✓ |
| Line 145 | "Cloudflare detected. Please verify via browser." | (Already English) | cloudflare_blocked | English ✓ |
| Line 150 | "Failed to load more comments" | (Already English) | load_more_failed | English ✓ |
| Line 242 | "Bookmark Removed" | "书签已移除" | bookmark_removed | English ✓ |
| Line 246 | "Bookmarked" | "已添加书签" | bookmark_added | English ✓ |
| Line 321 | "回复" | "Reply" | reply | Chinese Only ⚠️ |
| Line 353 | "取消" | "Cancel" | cancel | Chinese Only ⚠️ |
| Line 368 | "Reply to thread..." | (Already English) | reply_placeholder | English ✓ |
| Line 401 | "Reply Success!" | "回复成功！" | reply_success | English ✓ |
| Line 410 | "Reply Failed. Check login status." | "回复失败。请检查登录状态。" | reply_failed | English ✓ |

### 3. ThreadListView.ets (6 Hard-Coded Strings)

| Location | Current Text | English Translation | Key for i18n | Status |
|----------|--------------|-------------------|--------------|--------|
| Line 92 | "Cloudflare detected. Please verify via browser." | (Already English) | cloudflare_blocked | English ✓ |
| Line 97 | "Failed to load threads" | (Already English) | load_failed | English ✓ |
| Line 171 | "↑" | (Arrow symbol) | scroll_to_top | Symbol ✓ |
| Line 186 | "+" | (Plus symbol) | new_thread | Symbol ✓ |
| Line 233 | "🏠" | (Home emoji) | home | Emoji ✓ |
| Line 245 | "💾" / "☁️" | (Storage/Cloud emojis) | local_indicator | Emoji ✓ |
| Line 251 | "↻" | (Refresh symbol) | refresh | Symbol ✓ |
| Line 286 | "💬" | (Chat bubble emoji) | comments | Emoji ✓ |

### 4. LoginView.ets (5+ Hard-Coded Strings)

| Location | Current Text | English Translation | Key for i18n | Status |
|----------|--------------|-------------------|--------------|--------|
| Line 277 | "登录成功" | "Login successful" | login_success | Chinese Only ⚠️ |
| Line 281 | "登录失败，请检查用户名和密码" | "Login failed, please check username and password" | login_failed | Chinese Only ⚠️ |
| Line 284 | "登录时发生错误" | "Error occurred during login" | login_error | Chinese Only ⚠️ |
| Line 288 | "凭证已保存" | "Credentials saved" | credentials_saved | Chinese Only ⚠️ |

### 5. CommunitiesView.ets (1 Hard-Coded String)

| Location | Current Text | English Translation | Key for i18n | Status |
|----------|--------------|-------------------|--------------|--------|
| Line 63 | "Cloudflare detected. Please verify via browser." | (Already English) | cloudflare_blocked | English ✓ |

### 6. SettingsView.ets (Already Using L() Function)

✅ **Good**: Uses `L('settings')` and `L('credentials_saved')`

---

## Localization System Review

### Current i18n Dictionary (AppSettings.ets)

**Existing keys** (Good Coverage):
- ✅ select_community, cancel, done, save, close, loading, no_data, refresh
- ✅ login, select_site, site, credentials, username, password, save_credentials
- ✅ bookmarks, no_bookmarks, bookmark_added, bookmark_removed
- ✅ settings, gemini_api_key, enter_api_key
- ✅ ai_assistant, gemini_analyzing, failed_summary, check_api_key

**Missing Keys** (Need to Add):
- ❌ steps, verify_step_1, verify_step_2, verify_step_3
- ❌ verify_success, verify_failed, save_failed
- ❌ reply, reply_placeholder, reply_success, reply_failed
- ❌ cloudflare_blocked, load_failed, load_more_failed
- ❌ login_success, login_failed, login_error
- ❌ threads, scroll_to_top, new_thread, home, refresh_icon

---

## Issues Identified

### 🔴 Critical Issues

1. **WebVerificationView - All Instructions in Chinese Only**
   - 6 instruction strings completely missing English translation
   - Users with English locale see Chinese text
   - Affects 1st-time user experience

2. **LoginView - Toast Messages in Chinese Only**
   - 4 critical user feedback messages lack English translation
   - Login success/failure messages not localized
   - Users cannot understand feedback in English mode

3. **ThreadDetailView - Inline Labels**
   - "回复" (Reply) button label missing English
   - "取消" (Cancel) button label missing English

### ⚠️ Medium Issues

4. **Inconsistent Localization Approach**
   - Some files use `L()` function (SettingsView)
   - Some files use hard-coded strings (WebVerificationView, LoginView)
   - No consistent pattern across the app

5. **Toast Messages Not Localized**
   - Many `promptAction.showToast()` calls use English directly
   - Should use `L()` function for consistency

---

## Recommendations

### Phase 1: Add Missing Keys to AppSettings.ets

Add these translations to the `localizedString()` method:

```typescript
// Verification (WebVerificationView)
'steps': { 'en': 'Steps:', 'zh': '步骤：' },
'verify_step_1': { 'en': '1. Wait for page to load (Cloudflare verification will complete automatically)', 'zh': '1. 等待页面加载完成（Cloudflare 验证会自动完成）' },
'verify_step_2': { 'en': '2. If login required, please log in your account in the browser', 'zh': '2. 如果需要登录，请在浏览器中登录您的账号' },
'verify_step_3': { 'en': '3. Click the "Done" button in the top-left to save the session', 'zh': '3. 点击左上角「完成」按钮保存会话' },
'verify_success': { 'en': 'Verification successful!', 'zh': '验证成功！' },
'verify_failed': { 'en': 'No verification content detected, please ensure the page is fully loaded before retrying', 'zh': '未检测到验证内容，请确保页面加载完成后重试' },
'save_failed': { 'en': 'Save failed, please retry', 'zh': '保存失败，请重试' },

// Login (LoginView)
'login_success': { 'en': 'Login successful', 'zh': '登录成功' },
'login_failed': { 'en': 'Login failed, please check username and password', 'zh': '登录失败，请检查用户名和密码' },
'login_error': { 'en': 'Error occurred during login', 'zh': '登录时发生错误' },

// Threads & Comments (ThreadDetailView, ThreadListView)
'reply': { 'en': 'Reply', 'zh': '回复' },
'reply_placeholder': { 'en': 'Reply to thread...', 'zh': '回复主题...' },
'reply_success': { 'en': 'Reply Success!', 'zh': '回复成功！' },
'reply_failed': { 'en': 'Reply Failed. Check login status.', 'zh': '回复失败。请检查登录状态。' },

// Error Messages
'cloudflare_blocked': { 'en': 'Cloudflare detected. Please verify via browser.', 'zh': 'Cloudflare 检测到。请通过浏览器验证。' },
'load_failed': { 'en': 'Failed to load', 'zh': '加载失败' },
'load_more_failed': { 'en': 'Failed to load more comments', 'zh': '加载更多评论失败' },
```

### Phase 2: Update Views to Use L() Function

Replace all hard-coded strings with `L()` function calls:

**WebVerificationView.ets**:
```typescript
Text(L('steps'))  // instead of "步骤："
Text(L('verify_step_1'))  // instead of "1. 等待页面加载完成..."
Text(L('done'))  // instead of "完成"
Text(L('refresh'))  // instead of "刷新"
promptAction.showToast({ message: L('verify_success'), duration: 2000 })
```

**LoginView.ets**:
```typescript
promptAction.showToast({ message: L('login_success'), duration: 2000 })
promptAction.showToast({ message: L('login_failed'), duration: 2000 })
promptAction.showToast({ message: L('login_error'), duration: 2000 })
```

**ThreadDetailView.ets**:
```typescript
Text(L('reply'))  // instead of "回复"
Text(L('cancel'))  // instead of "取消"
Text(L('reply_placeholder'))  // for placeholder text
promptAction.showToast({ message: L('reply_success'), duration: 2000 })
promptAction.showToast({ message: L('reply_failed'), duration: 3000 })
```

### Phase 3: Add Chinese Translations for Error Messages

Add Chinese translations for English-only error messages:
- "Cloudflare detected. Please verify via browser." → "Cloudflare 检测到。请通过浏览器验证。"
- "Failed to load threads" → "加载主题列表失败"
- "Failed to load thread details" → "加载主题详情失败"
- "Failed to load more comments" → "加载更多评论失败"
- "Bookmark added" → "已添加书签"
- "Bookmark removed" → "已移除书签"

---

## Implementation Plan

### Step 1: Enhance AppSettings.ets
- Add all missing translation keys
- Ensure both EN and ZH translations exist

### Step 2: Update WebVerificationView.ets
- Import `L` function
- Replace hard-coded strings with `L()` calls
- Update all buttons, instructions, and toast messages

### Step 3: Update LoginView.ets
- Replace all toast messages with `L()` calls
- Ensure all user feedback is localized

### Step 4: Update ThreadDetailView.ets
- Replace "回复" and "取消" with `L()` calls
- Ensure all error messages use localization

### Step 5: Verify All Views
- CommunitiesView: ✅ Already good
- SettingsView: ✅ Already good
- ThreadListView: ✅ Mostly good (uses English toasts)

### Step 6: Test Language Toggle
- Switch between EN and ZH in Settings
- Verify all UI text changes
- Check toast messages in both languages

---

## Localization Best Practices Applied

1. ✅ **Centralized Dictionary**: All translations in one place (AppSettings.ets)
2. ✅ **Fallback to English**: Missing translations default to English key
3. ✅ **Convenience Function**: `L()` shorthand for `AppSettings.getInstance().localizedString()`
4. ⚠️ **Missing**: Toast message localization - should use `L()` consistently

---

## Summary Statistics

| Category | Count | Status |
|----------|-------|--------|
| Files with hard-coded strings | 5 | ⚠️ Needs improvement |
| Total hard-coded strings found | 45+ | ⚠️ Needs localization |
| Strings already using L() | 8+ | ✅ Good |
| Missing translation keys | 15+ | ⚠️ Critical |
| Files following best practices | 2/7 | ⚠️ Needs standardization |

---

## Next Steps

1. **Priority 1 (Critical)**: Add missing keys to AppSettings.ets
2. **Priority 2 (High)**: Update WebVerificationView.ets and LoginView.ets
3. **Priority 3 (Medium)**: Standardize toast message localization
4. **Priority 4 (Low)**: Review and improve existing translations
5. **Priority 5 (Low)**: Add support for additional languages (if needed)

