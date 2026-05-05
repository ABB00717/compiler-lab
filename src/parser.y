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

/* Buffer for multi-identifier declarations */
char *id_buffer[100];
int id_count = 0;

void add_to_buffer(const char *name) {
    id_buffer[id_count++] = strdup(name);
}

void clear_buffer() {
    for (int i = 0; i < id_count; i++) {
        free(id_buffer[i]);
    }
    id_count = 0;
}

/* Buffer for parameter types */
SymbolType param_buffer[100];
int param_count = 0;

void add_param_type(SymbolType ty) {
    param_buffer[param_count++] = ty;
}

TypeList* create_type_node(SymbolType ty, TypeList *next) {
    TypeList *node = (TypeList *)malloc(sizeof(TypeList));
    node->type = ty;
    node->next = next;
    return node;
}

void check_params(const char *name, TypeList *actual) {
    Symbol *s = lookup_symbol(name);
    if (!s || (s->class != CLASS_FUNC && s->class != CLASS_PROC)) return;
    TypeList *formal = s->params;
    int pos = 1;
    while (formal && actual) {
        if (formal->type != actual->type && !(formal->type == TYPE_REAL && actual->type == TYPE_INTEGER)) {
            fprintf(stderr, "Semantic Error: Parameter %d type mismatch for '%s' at line %d.\n", pos, name, linenum);
        }
        formal = formal->next;
        actual = actual->next;
        pos++;
    }
    if (formal || actual) {
        fprintf(stderr, "Semantic Error: Parameter count mismatch for '%s' at line %d.\n", name, linenum);
    }
}

Symbol *last_func = NULL;
%}

%union {
    int i_val;
    double r_val;
    char *s_val;
    SymbolType type;
    TypeList *params;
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
%type <type> type expression
%type <params> expression_list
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
    const_decls CONST ID '=' expression ';' {
        insert_symbol($3, CLASS_CONST, $5);
    }
    | /* empty */
    ;

var_decls:
    var_decls VAR identifier_list ':' type optional_var_init ';' {
        for (int i = 0; i < id_count; i++) {
            insert_symbol(id_buffer[i], CLASS_VAR, $5);
        }
        clear_buffer();
    }
    | /* empty */
    ;

optional_var_init:
    '=' expression
    | /* empty */
    ;

identifier_list:
    ID { add_to_buffer($1); }
    | identifier_list ',' ID { add_to_buffer($3); }
    ;

type:
    INTEGER { $$ = TYPE_INTEGER; }
    | REAL { $$ = TYPE_REAL; }
    | STRING { $$ = TYPE_STRING; }
    | BOOLEAN { $$ = TYPE_BOOLEAN; }
    | ARRAY '[' INT_LIT ',' INT_LIT ']' OF type { $$ = $8; /* Simplification for now */ }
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
    subprogram_head
    declarations
    compound_statement_no_pop
    ID {
        char *start_id = pop_name();
        if (strcasecmp(start_id, $4) != 0) {
            fprintf(stderr, "Semantic Error: Subprogram end ID '%s' does not match start ID '%s' at line %d.\n", $4, start_id, linenum);
        }
        free(start_id);
        pop_scope();
    }
    ;

subprogram_head:
    FUNCTION ID { 
        last_func = insert_symbol($2, CLASS_FUNC, TYPE_VOID);
        push_name($2);
        push_scope(); 
    } formal_args ':' type ';' { 
        if (last_func) {
            last_func->type = $6;
            for (int i = param_count - 1; i >= 0; i--) {
                last_func->params = create_type_node(param_buffer[i], last_func->params);
            }
        }
        param_count = 0;
    }
    | PROCEDURE ID { 
        last_func = insert_symbol($2, CLASS_PROC, TYPE_VOID);
        push_name($2);
        push_scope(); 
    } formal_args ';' { 
        if (last_func) {
            for (int i = param_count - 1; i >= 0; i--) {
                last_func->params = create_type_node(param_buffer[i], last_func->params);
            }
        }
        param_count = 0;
    }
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
    identifier_list_param ':' type {
        for (int i = 0; i < id_count; i++) {
            insert_symbol(id_buffer[i], CLASS_PARAM, $3);
            add_param_type($3);
        }
        clear_buffer();
    }
    ;

identifier_list_param:
    ID { add_to_buffer($1); }
    | identifier_list_param ',' ID { add_to_buffer($3); }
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
    ID ASSIGN expression { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        if (s && s->class == CLASS_CONST) {
            fprintf(stderr, "Semantic Error: Constant '%s' cannot be reassigned at line %d.\n", $1, linenum);
        }
        if (s && s->type != $3 && !(s->type == TYPE_REAL && $3 == TYPE_INTEGER)) {
            fprintf(stderr, "Semantic Error: Type mismatch in assignment to '%s' at line %d.\n", $1, linenum);
        }
    }
    | ID '[' expression ']' ASSIGN expression { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        if (s && s->class == CLASS_CONST) {
            fprintf(stderr, "Semantic Error: Constant '%s' cannot be reassigned at line %d.\n", $1, linenum);
        }
        if (s && s->type != $6 && !(s->type == TYPE_REAL && $6 == TYPE_INTEGER)) {
            fprintf(stderr, "Semantic Error: Type mismatch in array assignment to '%s' at line %d.\n", $1, linenum);
        }
    }
    ;

proc_invocation:
    ID '(' expression_list ')' { 
        check_id($1); 
        check_params($1, $3);
    }
    | ID { 
        check_id($1); 
        check_params($1, NULL);
    }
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
    expression { $$ = create_type_node($1, NULL); }
    | expression_list ',' expression { 
        TypeList *curr = $1;
        while (curr->next) curr = curr->next;
        curr->next = create_type_node($3, NULL);
        $$ = $1;
    }
    | /* empty */ { $$ = NULL; }
    ;

expression:
    INT_LIT { $$ = TYPE_INTEGER; }
    | REAL_LIT { $$ = TYPE_REAL; }
    | STR_LIT { $$ = TYPE_STRING; }
    | TRUE { $$ = TYPE_BOOLEAN; }
    | FALSE { $$ = TYPE_BOOLEAN; }
    | ID { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        $$ = (s ? s->type : TYPE_VOID);
    }
    | ID '[' expression ']' { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        $$ = (s ? s->type : TYPE_VOID); 
    }
    | ID '(' expression_list ')' { 
        check_id($1); 
        check_params($1, $3);
        Symbol *s = lookup_symbol($1);
        if (s && s->class == CLASS_PROC) {
            fprintf(stderr, "Semantic Error: Procedure '%s' used in expression at line %d.\n", $1, linenum);
        }
        $$ = (s ? s->type : TYPE_VOID);
    }
    | '(' expression ')' { $$ = $2; }
    | '-' expression %prec UMINUS { $$ = $2; }
    | NOT expression { $$ = $2; }
    | expression '+' expression { $$ = ($1 == TYPE_REAL || $3 == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER); }
    | expression '-' expression { $$ = ($1 == TYPE_REAL || $3 == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER); }
    | expression '*' expression { $$ = ($1 == TYPE_REAL || $3 == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER); }
    | expression '/' expression { $$ = TYPE_REAL; }
    | expression MOD expression { $$ = TYPE_INTEGER; }
    | expression '<' expression { $$ = TYPE_BOOLEAN; }
    | expression LE expression { $$ = TYPE_BOOLEAN; }
    | expression '=' expression { $$ = TYPE_BOOLEAN; }
    | expression GE expression { $$ = TYPE_BOOLEAN; }
    | expression '>' expression { $$ = TYPE_BOOLEAN; }
    | expression NE expression { $$ = TYPE_BOOLEAN; }
    | expression AND expression { $$ = TYPE_BOOLEAN; }
    | expression OR expression { $$ = TYPE_BOOLEAN; }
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
