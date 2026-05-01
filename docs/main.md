# Project 2 報告

此次 Project 2 基於文學程式設計的思想完成，透過撰寫文件，並配合 LLM 生成所有的 Lex & Yacc 原始碼。這次 Projcet 2 要求學生基於 Porject 1 的 Lex 原始碼，使用 Yacc 完成 Delphi 的 LALR(1) 剖析器。

## 文學程式設計綱要

文學程式設計中的 Weaving 和 Tangle 的部份都由大語言模型負責。不過這 Markdown 文件本身即為文件，因此不需要 Weave 的部份，大語言模型只須負責 Tangle 即可。我們會在每次 Weave 完成以後，都特地在 commit 的標頭加上 (weave) 標籤，這樣一來，大語言模型就可以根據 weave 後的 diff 去查看哪裡應該要修改，藉此減少 Token 消耗。

詳細的 Lex/Yacc 使用都應該直接參考目錄 `docs/` 裡頭的文件。但總之，Yacc 會自動生成 `yyparse` 函式，該函式透過 `yylex` 檢查輸入流並檢查其輸入是否符合預定的語法結構。

## 編譯器語法分析（Syntax Analysis）實做綱要

幾個規則：

- 使用 BNF 範式
- 使用 Bottom-up 中的 LALR(1) Parsing (搭配 Yacc)
- 在原始碼中的某個區塊，必須明確列出所有的 BNF（或是 EBNF），並且在每個規則明確說明你對照的是哪個 BNF
- 若剖析器同時可以選擇 Shift 或是 Reduce，則應當詳細的講出處裡的規則

## Yacc 運作原理

- 移進 (Shift) 將當前預看標記壓入堆疊，並轉換到新狀態。堆疊深度增加。
- 歸約 (Reduce) 當堆疊頂部符合某條語法規則的右側時，將其彈出並替換為左側的非終端符號。堆疊深度減少，執行關聯動作。
- 接受 (Accept) 當整個輸入流被成功匹配至起始符號且無餘留輸入時，宣告解析成功。返回解析器調用者值 0。
- 錯誤 (Error) 當輸入標記與當前狀態下的任何合法轉移都不匹配時，啟動錯誤恢復機制。調用 `yyerror()` 試圖恢復解析。

Yacc 檔案有三個部份：

1. 宣告：C 語言的所有宣告，以及運算子的優先級與結合律設定
2. 規則：定義上下文無關文法及其對應的語意動作
3. 程式：輔助程式

## Delphi 語言之詳細語法設計

根據 `proj2.pdf` 的規範，剖析器必須能夠精確識別以下語法結構：

### 程式與子程式結構

- 程式 (Program)：
  - 格式：`program <identifier>; <decls> <subprograms> begin <stmts> end <identifier>.`
  - 關鍵點：結尾必須重複程式名稱識別碼，且以 `.` 號結束。
- 子程式 (Functions & Procedures)：
  - Function：`function <id>(<formal_args>): <type>; <decls> begin <stmts> end <id>;`
  - Procedure：`procedure <id>(<formal_args>); <decls> begin <stmts> end <id>;`
  - 關鍵點：結尾必須重複子程式名稱，且以 `;` 號結束。子程式內部不可再巢狀定義其他子程式。

### 宣告規則 (Declarations)

- 常數 (Constants)：`const <id> = <expression>;`（支援多個常數定義）。
- 變數 (Variables)：`var <identifier_list>: <type> [= <expression>];`（支援宣告時初始化）。
- 陣列 (Arrays)：`<id>: array [<lower>, <upper>] of <type>;`。其中 `<lower>` 與 `<upper>` 為整數。

### 敘述句與控制流 (Statements & Control Flow)

- 簡單敘述 (Simple Statements)：包含賦值（`:=`）、程序呼叫、`read`、`write`、`writeln` 與 `return`。
- 結構化敘述 (Structured Statements)：
  - Conditional：`if (<boolean_expr>) then <stmt> [else <stmt>]`。
  - While Loop：`while (<boolean_expr>) do <stmt>`。
  - For Loop：`for <counter> := <init_exp> to <final_exp> do <stmt>`。
  - Repeat Loop：`repeat <stmts> until <boolean_expr>;`。

## 語意檢查 (Semantic Analysis) 準則

剖析器在歸約時應執行以下簡單的語意檢查：

- 名稱一致性 (Name Consistency)：
  - 檢查 `end` 之後的識別碼是否與 `program`、`function` 或 `procedure` 起始定義的識別碼完全一致（Case-insensitive）。
- 型別匹配 (Type Matching)：
  - 賦值運算（Assignment）的左側與右側表達式型別必須一致。
  - 函式呼叫時，實參與形參的數量及型別必須一致。
- 常數保護 (Constant Protection)：
  - 已定義為 `const` 的識別碼不可作為賦值運算的左值。
- 迴圈計數器保護 (Loop Counter Protection)：
  - 在 `for` 迴圈內，計數器變數（Counter）不可被重新賦值或修改。
- 範疇管理 (Scope Rules)：
  - 變數尋找必須由當前範疇向外遞迴尋找（Local -> Global）。

## 符號表設計細節

符號表中的 **Class** 與 **Type** 屬性應採用以下枚舉定義：

| **屬性分類**    | **合法值 (Enumeration)**                                     |
| --------------- | ------------------------------------------------------------ |
| **Class**       | `variable`, `constant`, `function`, `procedure`, `parameter` |
| **Type**        | `integer`, `real`, `string`, `boolean`, `void`               |
| **Scope Level** | `0` (Global), `1` (Subprogram), `2+` (Nested Blocks)         |

## 符號表和 Scope 管理

- 進入範疇 (Push Scope)：當解析器遇到程式起始、函數定義或 `begin...end` 區塊時，必須壓入一個新的符號表 。
- 退出範疇 (Pop Scope)：當解析器歸約到區塊結束時，彈出當前的符號表，銷毀該範疇內的局部變數定義 。
- 符號尋找 (Lookup)：採取由內向外的搜尋策略。首先在最頂層的範疇尋找標識符，若未找到則遞迴向父範疇搜尋，直到全域範疇 。

| **屬性名稱**      | **內容描述**                         | **應用場景**                     |
| ----------------- | ------------------------------------ | -------------------------------- |
| **Lexeme**        | 原始識別碼字串                       | 用於名稱比對與錯誤報告           |
| **Class**         | 類別（變數、常數、函數、參數等）     | 驗證操作合法性（如常數不可賦值） |
| **Type**          | 資料型別（Integer, Real 等）         | 進行型別匹配檢查                 |
| **Scope Level**   | 巢狀深度編號                         | 管理範疇層次                     |
| **Value/Address** | 對於常數儲存其值，變數儲存記憶體位置 | 後續代碼生成階段使用             |

## 符號表介面設計 (Symbol Table Interface Design)

為了實現專案要求的巢狀範疇管理，我們將符號表實作為一個具備「推入/彈出」功能的堆疊結構。每個範疇包含其所擁有的符號串列，並指向其父範疇。

### 資料結構定義

```c
/* 符號類別 */
typedef enum {
    CLASS_VAR,      // 變數
    CLASS_CONST,    // 常數
    CLASS_FUNC,     // 函數
    CLASS_PROC,     // 過程
    CLASS_PARAM     // 參數
} SymbolClass;

/* 資料型別 */
typedef enum {
    TYPE_INTEGER,
    TYPE_REAL,
    TYPE_STRING,
    TYPE_BOOLEAN,
    TYPE_VOID
} SymbolType;

/* 符號節點 */
typedef struct Symbol {
    char *name;             // 識別碼名稱
    SymbolClass class;      // 類別
    SymbolType type;        // 型別
    int scope_level;        // 巢狀層級
    struct Symbol *next;    // 鏈結下一個符號
} Symbol;

/* 範疇節點 (Scope Stack Node) */
typedef struct Scope {
    Symbol *symbols;        // 此範疇內的符號串列
    struct Scope *parent;   // 指向父範疇
    int level;              // 層級編號
} Scope;
```

### 操作介面宣告

- `void push_scope()`: 當解析器進入 `program`、`function`、`procedure` 或 `begin...end` 區塊時呼叫。
- `void pop_scope()`: 當解析器歸約到對應的 `end` 時呼叫。
- `Symbol* insert_symbol(const char *name, SymbolClass cl, SymbolType ty)`: 在當前範疇插入符號。若名稱已存在於「當前範疇」，則應報錯（重複定義）。
- `Symbol* lookup_symbol(const char *name)`: 採取由內向外的搜尋策略，遍歷所有可見範疇。

## Delphi 語言之正式 BNF 語法定義

以下為設計階段擬定之 BNF 語法，後續將直接轉換為 Yacc 語法規則。

### 1. 程式與宣告部分

```bnf
<program> ::= PROGRAM ID ';' <declarations> <subprogram_declarations> <compound_statement> ID '.'

<declarations> ::= <const_decls> <var_decls>

<const_decls> ::= CONST <const_list> | <empty>
<const_item> ::= ID '=' <expression> ';'

<var_decls> ::= VAR <var_list> | <empty>
<var_item> ::= <id_list> ':' <type> ';'
             | <id_list> ':' <type> '=' <expression> ';'
```

### 2. 子程式宣告部分

```bnf
<subprogram_decl> ::= <subprogram_head> <declarations> <compound_statement> ID ';'
<subprogram_head> ::= FUNCTION ID <formal_args> ':' <type> ';'
                    | PROCEDURE ID <formal_args> ';'
```

### 3. 控制流與敘述句部分

```bnf
<statement> ::= <simple_stmt> | <struct_stmt>
<struct_stmt> ::= <compound_statement> | <if_stmt> | <while_stmt> | <for_stmt> | <repeat_stmt>

<if_stmt> ::= IF <expression> THEN <statement> | IF <expression> THEN <statement> ELSE <statement>
<while_stmt> ::= WHILE <expression> DO <statement>
<for_stmt> ::= FOR ID ':=' <expression> TO <expression> DO <statement>
<repeat_stmt> ::= REPEAT <statement_list> UNTIL <expression> ';'
```
