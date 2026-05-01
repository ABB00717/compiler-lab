%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h> /* for strcasecmp */

#define MAX_LINE_LENG 256

#define LIST     strcat(buf, yytext)
#define token(t) { LIST; printf("<%s>\n", t); }
#define tokenInteger(t, i) { LIST; printf("<%s:%d>\n", t, i); }
#define tokenString(t, s) { LIST; printf("<%s:%s>\n", t, s); }

int linenum = 1;
char buf[MAX_LINE_LENG];

#define HASH_SIZE 1009
typedef struct SymNode {
    char *name;
    struct SymNode *next;
} SymNode;

SymNode *sym_table[HASH_SIZE];
char *sym_order[HASH_SIZE];
int sym_cnt = 0;

void create() {
    for (int i = 0; i < HASH_SIZE; i++) {
        sym_table[i] = NULL;
    }
    sym_cnt = 0;
}

unsigned int hash(const char *str) {
    unsigned int h = 0;
    while (*str) {
        // h = h * 33 + *str++;
        h = (h << 5) + h + *str++;
    }
    return h % HASH_SIZE;
}

int lookup(const char *s) {
    unsigned int idx = hash(s);
    SymNode *curr = sym_table[idx];
    while (curr) {
        if (strcmp(curr->name, s) == 0) return idx;
        curr = curr->next;
    }
    return -1;
}

int insert(const char *s) {
    if (lookup(s) != -1) return lookup(s);
    unsigned int idx = hash(s);
    SymNode *node = (SymNode *)malloc(sizeof(SymNode));
    node->name = strdup(s);
    node->next = sym_table[idx];
    sym_table[idx] = node;
    sym_order[sym_cnt++] = node->name;
    return idx;
}

void dump() {
    printf("Symbol Table:\n");
    for (int i = 0; i < sym_cnt; i++) {
        printf("%s\n", sym_order[i]);
    }
}

const char* keywords[] = {
    "and", "mod", "not", "or",
    "array", "boolean", "begin", "case", "const", "continue", "do", "downto", "else", "end", "exit", "false", "for", "function", "goto", "if",
    "in", "integer", "loop", "of", "procedure", "program", "repeat", "return", "real", "string", "then", "to", "true", "type", "until", "var",
    "while", "write", "writeln"
};
#define NUM_KEYWORDS 39

void to_upper(char* dest, const char* src) {
    while(*src) {
        *dest = (*src >= 'a' && *src <= 'z') ? (*src - 'a' + 'A') : *src;
        dest++; src++;
    }
    *dest = '\0';
}
%}

%x C_COMMENT
%x CPP_COMMENT

%%

","         { token("','"); }
":"         { token("':'"); }
"."         { token("'.'"); }
";"         { token("';'"); }
"("         { token("'('"); }
")"         { token("')'"); }
"["         { token("'['"); }
"]"         { token("']'"); }
"{"         { token("'{'"); }
"}"         { token("'}'"); }

"+"         { token("'+'"); }
"-"         { token("'-'"); }
"*"         { token("'*'"); }
"/"         { token("'/'"); }
"<"         { token("'<'"); }
"<="        { token("'<='"); }
">="        { token("'>='"); }
">"         { token("'>'"); }
"="         { token("'='"); }
"<>"        { token("'<>'"); }
":="        { token("':='"); }

[0-9]+      { tokenInteger("integer", atoi(yytext)); }

[+-]?[0-9]+\.[0-9]+([eE][+-]?[0-9]+)? { tokenString("real", yytext); }

[a-zA-Z][a-zA-Z0-9]* {
    int is_kw = 0;
    for (int i = 0; i < NUM_KEYWORDS; i++) {
        if (strcasecmp(yytext, keywords[i]) == 0) {
            char upper_kw[MAX_LINE_LENG];
            to_upper(upper_kw, yytext);
            LIST;
            printf("<%s>\n", upper_kw);
            is_kw = 1;
            break;
        }
    }
    if (!is_kw) {
        tokenString("id", yytext);
        insert(yytext);
    }
}

\"([^\"\n]|\"\")*\" {
    LIST;
    char parsed[MAX_LINE_LENG];
    int j = 0;
    for (int i = 1; i < yyleng - 1; i++) {
        // Translate "" into "
        if (yytext[i] == '"' && yytext[i+1] == '"') {
            parsed[j++] = '"';
            i++;
        } else {
            parsed[j++] = yytext[i];
        }
    }
    parsed[j] = '\0';
    printf("<%s:%s>\n", "string", parsed);
}

"//"        { LIST; BEGIN(CPP_COMMENT); }
<CPP_COMMENT>\n {
    LIST;
    printf("%d: %s", linenum++, buf);
    buf[0] = '\0';
    BEGIN(INITIAL);
}
<CPP_COMMENT>. { LIST; }

"(*"        { LIST; BEGIN(C_COMMENT); }
<C_COMMENT>"*)" { LIST; BEGIN(INITIAL); }
<C_COMMENT>\n {
    LIST;
    printf("%d: %s", linenum++, buf);
    buf[0] = '\0';
}
<C_COMMENT>. { LIST; }

\n      {
    LIST;
    printf("%d: %s", linenum++, buf);
    buf[0] = '\0';
}

[ \t]*  { LIST; }

.       {
    LIST;
    printf("%d:%s\n", linenum+1, buf);
    printf("bad character:'%s'\n", yytext);
    exit(-1);
}

<<EOF>> {
    if (buf[0] != '\0') {
        printf("%d: %s\n", linenum, buf);
        buf[0] = '\0';
    }
    return 0;
}

%%

int yywrap() {
    return 1;
}

int main(int argc, char **argv) {
    create();
    yylex();
    dump();
    return 0;
}
