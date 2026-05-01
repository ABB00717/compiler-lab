# 符號表與範疇管理 (Symbol Table & Scope Management)

符號表是編譯器的核心組件，負責追蹤所有識別碼（變數、常數、函式等）的屬性與可見性。在 Delphi- 的實作中，我們特別強調了大小寫不敏感（Case-insensitivity）與巢狀範疇（Nested Scopes）的處理。

## 資料結構：巢狀 Scope 堆疊

我們採用了「堆疊式鏈結串列」來模擬 Scope 的階層結構。

### 1. Symbol 節點
每個 `Symbol` 結構儲存了識別碼的關鍵屬性：
*   **Name**: 原始字串（Lexeme）。
*   **Class**: 識別碼類別（如 `CLASS_VAR`, `CLASS_FUNC` 等）。
*   **Type**: 資料型別（如 `TYPE_INTEGER`, `TYPE_REAL` 等）。
*   **Scope Level**: 該符號被定義時的深度。

### 2. Scope 節點
每個 `Scope` 結構代表一個獨立的範疇層級：
*   **symbols**: 指向該範疇內所有符號的鏈結串列。
*   **parent**: 指向上一層（外部）範疇的指標。

## 關鍵操作與設計思維

### 大小寫不敏感
為了符合 Delphi 的規範，我們在 `insert_symbol` 與 `lookup_symbol` 中一律採用 `strcasecmp()` 進行名稱比對。這確保了 `MyVar` 與 `myvar` 在符號表中被視為同一個實體。

### 由內而外的搜尋策略 (Recursive Lookup)
在 `lookup_symbol()` 中，搜尋從當前的 `current_scope` 開始。如果在當前層級找不到目標，我們會透過 `parent` 指標遞迴地向外層搜尋，直到抵達 Global Scope (Level 0)。這種設計自然地支援了「區域變數屏蔽全域變數」的語意。

### 嚴格的重複定義檢查
在插入新符號時，我們呼叫 `lookup_symbol_local()`。這個函式**僅搜尋當前範疇**。如果名稱在同一層級已存在，則拋出語意錯誤（Semantic Error），防止同一範疇內出現重複的定義，但允許內部範疇定義與外部同名的符號。
