# 編譯與測試指南 (Usage Guide)

本文件說明如何建立專案環境、編譯剖析器以及執行測試腳本。

## 1. 編譯環境需求
*   **GCC**: C 語言編譯器。
*   **Lex (Flex)**: 詞法分析產生器。
*   **Yacc (Bison)**: 語法分析產生器。
*   **Make**: 自動化建立工具。

## 2. 建立專案
在專案根目錄下執行以下指令進行編譯：

```bash
make -C src
```

這會產生一個名為 `parser` 的執行檔於 `src/` 目錄中。

## 3. 執行測試
您可以直接對單一檔案執行剖析，或是執行批次測試：

### 對單一檔案執行
```bash
./src/parser test/HelloWorld.del
```

### 執行全體測試案例
```bash
for f in test/*.del test/*.pas; do 
    echo "Testing $f..."; 
    ./src/parser "$f"; 
done
```

## 4. 輸出解讀
*   **成功**: 畫面會列印行號、Token 清單，並在最後顯示 `Parsing successful!`。
*   **失敗**: 會顯示發生錯誤的行號、錯誤訊息（如 `syntax error`），並印出該行的 Line Buffer 內容以便除錯。
