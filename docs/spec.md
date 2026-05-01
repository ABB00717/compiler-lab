# Delphi- 語言正式規範 (Language Manual)

本文件定義了本編譯器支援的 Delphi- 語言子集語法。

## 1. 詞法定義 (Lexical Definitions)

### 識別碼 (Identifiers)

- 必須以英文字母開頭。
- 後續可包含英文字母或數字。
- 不支援底線 `_`。
- 大小寫不敏感 (Case-insensitive)。

### 常數 (Constants)

- **Integer**: 一連串數字。
- **Real**: 包含小數點與可選科學記號（如 `1.23e-4`）。
- **String**: 雙引號括起來的字元串，支援雙引號轉義（如 `""`）。
- **Boolean**: `true` 或 `false`。

## 2. 語法結構 (BNF)

### 程式 (Program)

```bnf
<program> ::= PROGRAM ID ';' <declarations> <subprograms> <compound_stmt> ID '.'
```

### 宣告 (Declarations)

```bnf
<var_item> ::= <id_list> ':' <type> ';'
             | <id_list> ':' <type> '=' <expression> ';'

<type> ::= INTEGER | REAL | STRING | BOOLEAN
         | ARRAY '[' <num> ',' <num> ']' OF <type>
```

### 敘述句 (Statements)

Delphi- 的敘述句採用 **Separator（分隔符）** 模型，分號 `;` 用於連接兩個敘述句。

- **Simple**: 賦值、讀取 (`read`)、寫入 (`write`, `writeln`)、回傳 (`return`)、子程式呼叫。
- **Structured**: `if-then-else`, `while-do`, `for-to-do`, `repeat-until`。

> **注意**: 在 `if-then-else` 結構中，`then` 之後的敘述句若有 `else` 接續，則該敘述句結尾**不可**加分號。

## 3. 運算子優先級

| 等級 | 類別 | 標記                            |
| ---- | ---- | ------------------------------- |
| 1    | 單元 | `-`, `not`                      |
| 2    | 乘除 | `*`, `/`, `mod`                 |
| 3    | 加減 | `+`, `-`                        |
| 4    | 關係 | `<`, `<=`, `=`, `>=`, `>`, `<>` |
| 5    | 邏輯 | `and`, `or`                     |
