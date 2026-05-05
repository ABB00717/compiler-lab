%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "symtab.h"

extern int linenum;
extern char buf[];
extern int yylex();
void yyerror(const char *s);

/* Stack to track names for end-consistency check */
char *name_stack[100];
int name_top = -1;

void push_name(const char *name) {
    name_stack[++name_top] = strdup(name);
}

char* pop_name() {
    return name_stack[name_top--];
}

void check_id(const char *name) {
    if (lookup_symbol(name) == NULL) {
        fprintf(stderr, "Semantic Error: Undeclared identifier '%s' at line %d.\n", name, linenum);
    }
}
%}

%union {
    int i_val;
    double r_val;
    char *s_val;
}

%token <s_val> ID
%token <i_val> INT_LIT
%token <r_val> REAL_LIT
%token <s_val> STR_LIT

%token AND MOD NOT OR
%token ARRAY BOOLEAN BEGIN_ CASE CONST CONTINUE DO DOWNTO ELSE END EXIT FALSE FOR FUNCTION GOTO IF IN INTEGER LOOP OF PROCEDURE PROGRAM REPEAT RETURN REAL STRING THEN TO TRUE TYPE UNTIL VAR WHILE WRITE WRITELN READ
%token LE GE NE ASSIGN

/* Precedence and Associativity */
%left OR
%left AND
%right NOT
%nonassoc '<' LE '=' GE '>' NE
%left '+' '-'
%left '*' '/' MOD
%right UMINUS
%nonassoc IF_WITHOUT_ELSE
%nonassoc ELSE

%type <s_val> optional_id

%%

/* 1. Program Structure */
program:
    PROGRAM ID {
        push_scope();
        insert_symbol($2, CLASS_FUNC, TYPE_VOID);
        push_name($2);
    } ';' 
    declarations
    subprogram_declarations
    compound_statement
    ID {
        char *start_id = pop_name();
        if (strcasecmp(start_id, $8) != 0) {
            fprintf(stderr, "Semantic Error: Program end ID '%s' does not match start ID '%s'.\n", $8, start_id);
        }
        free(start_id);
        pop_scope();
    }
    '.'
    ;

optional_id:
    ID { $$ = $1; }
    | /* empty */ { $$ = NULL; }
    ;

optional_semi:
    ';'
    | /* empty */
    ;

optional_dot:
    '.'
    | /* empty */
    ;

/* 2. Declarations */
declarations:
    const_decls var_decls
    ;

const_decls:
    CONST const_list
    | /* empty */
    ;

const_list:
    const_item
    | const_list const_item
    ;

const_item:
    ID '=' expression ';' {
        insert_symbol($1, CLASS_CONST, TYPE_VOID);
    }
    ;

var_decls:
    VAR var_list
    | /* empty */
    ;

var_list:
    var_item
    | var_list var_item
    ;

var_item:
    identifier_list ':' type ';'
    | identifier_list ':' type '=' expression ';'
    ;

identifier_list:
    ID { insert_symbol($1, CLASS_VAR, TYPE_VOID); }
    | identifier_list ',' ID { insert_symbol($3, CLASS_VAR, TYPE_VOID); }
    ;

type:
    INTEGER
    | REAL
    | STRING
    | BOOLEAN
    | ARRAY '[' INT_LIT ',' INT_LIT ']' OF type
    ;

/* 3. Subprograms */
subprogram_declarations:
    subprogram_list
    | /* empty */
    ;

subprogram_list:
    subprogram_decl ';'
    | subprogram_list subprogram_decl ';'
    ;

subprogram_decl:
    subprogram_head { push_scope(); }
    declarations
    compound_statement_no_pop
    ID {
        char *start_id = pop_name();
        if (strcasecmp(start_id, $5) != 0) {
            fprintf(stderr, "Semantic Error: Subprogram end ID '%s' does not match start ID '%s'.\n", $5, start_id);
        }
        free(start_id);
        pop_scope();
    }
    ;

subprogram_head:
    FUNCTION ID { push_name($2); } formal_args ':' type ';' { insert_symbol($2, CLASS_FUNC, TYPE_VOID); }
    | PROCEDURE ID { push_name($2); } formal_args ';' { insert_symbol($2, CLASS_PROC, TYPE_VOID); }
    ;

formal_args:
    '(' parameter_list ')'
    | /* empty */
    ;

parameter_list:
    parameter_item
    | parameter_list ',' parameter_item
    ;

parameter_item:
    identifier_list_param ':' type
    ;

identifier_list_param:
    ID { insert_symbol($1, CLASS_PARAM, TYPE_VOID); }
    | identifier_list_param ',' ID { insert_symbol($3, CLASS_PARAM, TYPE_VOID); }
    ;

/* 4. Statements (Separator Model) */
compound_statement:
    BEGIN_ { push_scope(); }
    statement_list
    END { pop_scope(); }
    ;

compound_statement_no_pop:
    BEGIN_
    statement_list
    END
    ;

statement_list:
    statement
    | statement_list ';' statement
    | /* empty */
    ;

statement:
    simple_stmt
    | struct_stmt
    | /* empty */
    ;

simple_stmt:
    assignment_stmt
    | proc_invocation
    | read_stmt
    | write_stmt
    | return_stmt
    ;

assignment_stmt:
    ID ASSIGN expression { check_id($1); }
    | ID '[' expression ']' ASSIGN expression { check_id($1); }
    ;

proc_invocation:
    ID '(' expression_list ')' { check_id($1); }
    | ID { check_id($1); }
    ;

read_stmt:
    READ '(' identifier_list_read ')' 
    | READ ID { check_id($2); }
    ;

identifier_list_read:
    ID { check_id($1); }
    | identifier_list_read ',' ID { check_id($3); }
    ;

write_stmt:
    WRITE expression
    | WRITE '(' expression_list ')'
    | WRITELN expression
    | WRITELN '(' expression_list ')'
    ;

return_stmt:
    RETURN
    | RETURN expression
    ;

struct_stmt:
    compound_statement
    | if_stmt
    | while_stmt
    | for_stmt
    | repeat_stmt
    ;

if_stmt:
    IF expression THEN statement %prec IF_WITHOUT_ELSE
    | IF expression THEN statement ELSE statement
    ;

while_stmt:
    WHILE expression DO statement
    ;

for_stmt:
    FOR ID ASSIGN expression TO expression DO statement { check_id($2); }
    ;

repeat_stmt:
    REPEAT statement_list UNTIL expression
    ;

/* 5. Expressions */
expression_list:
    expression
    | expression_list ',' expression
    | /* empty */
    ;
expression:
    INT_LIT
    | REAL_LIT
    | STR_LIT
    | TRUE
    | FALSE
    | ID { check_id($1); }
    | ID '[' expression ']' { check_id($1); }
    | ID '(' expression_list ')' { check_id($1); }
    | '(' expression ')'
    | '-' expression %prec UMINUS
    | NOT expression
    | expression '+' expression
    | expression '-' expression
    | expression '*' expression
    | expression '/' expression
    | expression MOD expression
    | expression '<' expression
    | expression LE expression
    | expression '=' expression
    | expression GE expression
    | expression '>' expression
    | expression NE expression
    | expression AND expression
    | expression OR expression
    ;

%%

#include "lex.yy.c"

void yyerror(const char *s) {
    fprintf(stderr, "Line %d: %s\n", linenum, buf);
    fprintf(stderr, "Error: %s\n", s);
}

int main(int argc, char **argv) {
    if (argc > 1) {
        FILE *file = fopen(argv[1], "r");
        if (!file) {
            fprintf(stderr, "Could not open %s\n", argv[1]);
            return 1;
        }
        yyin = file;
    }
    
    if (yyparse() == 0) {
        printf("\nParsing successful!\n");
    }
    return 0;
}
