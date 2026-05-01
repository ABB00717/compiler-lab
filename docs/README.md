# Project 2: Delphi- Parser 報告與說明文件

歡迎閱讀 Delphi- 編譯器專案的第二階段：語法分析器（Parser）實作報告。本文件集採用**文學程式設計（Literate Programming）**的思想編寫，旨在同時提供「技術手冊」與「開發心路歷程」。

## 目錄導覽

1.  **[Delphi- 語言規範 (spec.md)](spec.md)**
    *   定義了 Delphi- 的正式 BNF 語法。
    *   說明了運算子優先級、宣告規範與控制流邏輯。
    *   適合作為語言的使用者手冊（Manual）。

2.  **[實作思維與架構導覽 (implementation.md)](implementation.md)**
    *   記錄了從 Lexer 到 Yacc 的開發決策。
    *   解釋了為什麼選擇 Bottom-up LALR(1) 以及如何處理語法歧義。
    *   符號表（Symbol Table）的巢狀設計細節。

3.  **[符號表與範疇管理 (symtab.md)](symtab.md)**
    *   專注於符號表的資料結構設計與 C 語言介面定義。

4.  **[編譯與測試指南 (usage.md)](usage.md)**
    *   如何使用 Makefile 建立專案。
    *   如何執行測試案例並解讀輸出。

## 文學程式設計實踐

在本專案中，我們透過 Markdown 文件記錄開發邏輯（Weaving），並將文件中的關鍵規格與代碼片段抽提出來成為實際的 `src/` 原始碼（Tangle）。每一次重大決策（例如修正 If-Else 的分號處理）都會反映在這些文件的敘述中，而非僅僅是修改程式碼。
