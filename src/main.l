%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <ctype.h>
#include "y.tab.h"

#define MAX_LINE_LENG 256

#define LIST     strcat(buf, yytext)
#define token(t) { LIST; printf("<%s>\n", #t); return t; }
#define tokenInteger(t, i) { LIST; printf("<%s: %d>\n", #t, i); yylval.i_val = i; return INT_LIT; }
#define tokenReal(t, r) { LIST; printf("<%s: %f>\n", #t, r); yylval.r_val = r; return REAL_LIT; }
#define tokenString(t, s) { LIST; printf("<%s: %s>\n", #t, s); yylval.s_val = strdup(s); return ID; }

int linenum = 1;
char buf[MAX_LINE_LENG];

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

[0-9]+      { tokenInteger(integer, atoi(yytext)); }

[+-]?[0-9]+\.[0-9]+([eE][+-]?[0-9]+)? { tokenReal(real, atof(yytext)); }

[a-zA-Z][a-zA-Z0-9]* {
    // Keywords are case-insensitive
    for (int i = 0; i < NUM_KEYWORDS; i++) {
        if (strcasecmp(yytext, keywords[i].name) == 0) {
            LIST;
            char upper[MAX_LINE_LENG];
            for (int j = 0; keywords[i].name[j]; j++) {
                upper[j] = toupper(keywords[i].name[j]);
                upper[j+1] = '\0';
            }
            printf("<%s>\n", upper);
            return keywords[i].token;
        }
    }
    // Identifiers (no underscores)
    tokenString(id, yytext);
}

\"([^\"\n]|\"\")*\" {
    LIST;
    char parsed[MAX_LINE_LENG];
    int j = 0;
    for (int i = 1; i < yyleng - 1; i++) {
        if (yytext[i] == '"' && yytext[i+1] == '"') {
            parsed[j++] = '"';
            i++;
        } else {
            parsed[j++] = yytext[i];
        }
    }
    parsed[j] = '\0';
    printf("<string: %s>\n", parsed);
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
    printf("%d:%s\n", linenum, buf);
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
