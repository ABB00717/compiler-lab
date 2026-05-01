# 實作思維與架構導覽 (Implementation Narrative)

本章節記錄了開發 Delphi- 剖析器時的關鍵技術決策與挑戰。

## 從 Top-Down 到 Bottom-Up 的轉向

在開發初期，我們曾考慮使用 Recursive-Descent（遞迴下降）方法實作。然而，根據專案要求使用 **Yacc** 的前提，我們最終確立了 **Bottom-Up LALR(1)** 的架構。

LALR(1) 的優勢在於處理複雜運算子優先級時非常直觀，僅需透過 Yacc 的 `%left` 與 `%right` 宣告即可解決，無需像 LL 語法那樣繁瑣地改寫 BNF 以消除左遞迴。

## 解決分號的迷思：結束符 vs 分隔符

這是開發過程中最顯著的挑戰。在 `HelloWorld.del` 與 `test_stmts.del` 的測試中，我們發現了兩者的差異：
*   **結束符 (Terminator)**: 每個敘述句結尾都必須有分號。這會導致 `if-else` 出現語法衝突。
*   **分隔符 (Separator)**: 這是標準 Pascal 的做法。分號出現在兩個敘述句「之間」。

為了完美契合 `if expr then stmt else stmt` 且不產生歧義，我們採用了 **Separator 加上「空語句 (Empty Statement) 容忍」** 的策略。這使得 Parser 能正確處理 `begin stmt; end` 這種常見但技術上在最後多了一個分號的寫法。

## 符號表 (Symbol Table) 的巢狀設計

為了符合 Scope 規則（由內向外尋找），我們實作了一個 **Scope Stack**。
*   進入 `program` 或子程式時，`push_scope` 會產生一個新的獨立命名空間。
*   所有識別碼的尋找 (Lookup) 都會從當前最頂層的 `Scope` 開始，若找不到則回溯至 `parent Scope`。
*   這種設計確保了 Local 變數能正確遮蔽 (Shadow) 同名的 Global 變數。
