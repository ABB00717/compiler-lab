%{
    #include <stdio.h>
%}

bin_digit [01]

%%

{bin_digit}* {
    printf("Binary: %s\n", yytext);
}

%%

int main() {
    yylex();
    fflush(yyout);
    exit(0);
}
