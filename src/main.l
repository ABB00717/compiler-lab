%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include "y.tab.h"

#define MAX_LINE_LENG 256

/* Revised macros for Project 2 to return tokens to Yacc */
#define LIST     strcat(buf, yytext)
#define token(t) { LIST; return t; }
#define tokenInteger(t, i) { LIST; yylval.i_val = i; return t; }
#define tokenReal(t, r) { LIST; yylval.r_val = r; return t; }
#define tokenString(t, s) { LIST; yylval.s_val = strdup(s); return t; }

int linenum = 1;
char buf[MAX_LINE_LENG];

/* Keywords table for case-insensitive lookup */
typedef struct {
    char *name;
    int token;
} Keyword;

Keyword keywords[] = {
    {"and", AND}, {"mod", MOD}, {"not", NOT}, {"or", OR},
    {"array", ARRAY}, {"boolean", BOOLEAN}, {"begin", BEGIN_}, {"case", CASE}, {"const", CONST}, {"continue", CONTINUE}, {"do", DO}, {"downto", DOWNTO}, {"else", ELSE}, {"end", END}, {"exit", EXIT}, {"false", FALSE}, {"for", FOR}, {"function", FUNCTION}, {"goto", GOTO}, {"if", IF},
    {"in", IN}, {"integer", INTEGER}, {"loop", LOOP}, {"of", OF}, {"procedure", PROCEDURE}, {"program", PROGRAM}, {"repeat", REPEAT}, {"return", RETURN}, {"real", REAL}, {"string", STRING}, {"then", THEN}, {"to", TO}, {"true", TRUE}, {"type", TYPE}, {"until", UNTIL}, {"var", VAR},
    {"while", WHILE}, {"write", WRITE}, {"writeln", WRITELN}, {"read", READ}
};
#define NUM_KEYWORDS 40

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

","         { token(','); }
":"         { token(':'); }
"."         { token('.'); }
";"         { token(';'); }
"("         { token('('); }
")"         { token(')'); }
"["         { token('['); }
"]"         { token(']'); }

"+"         { token('+'); }
"-"         { token('-'); }
"*"         { token('*'); }
"/"         { token('/'); }
"<"         { token('<'); }
"<="        { token(LE); }
">="        { token(GE); }
">"         { token('>'); }
"="         { token('='); }
"<>"        { token(NE); }
":="        { token(ASSIGN); }

[0-9]+      { tokenInteger(INT_LIT, atoi(yytext)); }

[+-]?[0-9]+\.[0-9]+([eE][+-]?[0-9]+)? { tokenReal(REAL_LIT, atof(yytext)); }

[a-zA-Z][a-zA-Z0-9_]* {
    // Case-insensitive keyword check
    for (int i = 0; i < NUM_KEYWORDS; i++) {
        if (strcasecmp(yytext, keywords[i].name) == 0) {
            LIST;
            return keywords[i].token;
        }
    }
    tokenString(ID, yytext);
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
    yylval.s_val = strdup(parsed);
    return STR_LIT;
}

"//"        { LIST; BEGIN(CPP_COMMENT); }
<CPP_COMMENT>\n {
    LIST;
    printf("%d: %s", linenum++, buf);
    buf[0] = '\0';
    BEGIN(INITIAL);
}
<CPP_COMMENT>. { LIST; }

"{"         { LIST; BEGIN(C_COMMENT); }
"(*"        { LIST; BEGIN(C_COMMENT); }
<C_COMMENT>"}"  { LIST; BEGIN(INITIAL); }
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
