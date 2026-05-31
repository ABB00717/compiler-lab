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

/* Temporary storage for array bounds */
int cur_array_start = 0;
int cur_array_end = 0;
int is_array_decl = 0;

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

typedef struct {
    SymbolType type;
    int is_const;
    SymbolValue val;
} ExprAttr;

Symbol *last_func = NULL;

#include <stdarg.h>

/* Code Generation State and Helpers */
FILE *f_out = NULL;
char *current_class_name = NULL;
int next_local_index = 0;
int in_main = 0;
int label_counter = 0;

int get_new_label() {
    return label_counter++;
}

int in_method = 0;

void emit(const char *format, ...) {
    if (!in_method) return;
    if (f_out == NULL) f_out = stdout;
    va_list args;
    va_start(args, format);
    fprintf(f_out, "    ");
    vfprintf(f_out, format, args);
    fprintf(f_out, "\n");
    va_end(args);
}

void emit_raw(const char *format, ...) {
    if (!in_method) return;
    if (f_out == NULL) f_out = stdout;
    va_list args;
    va_start(args, format);
    vfprintf(f_out, format, args);
    fprintf(f_out, "\n");
    va_end(args);
}

void emit_decl(const char *format, ...) {
    if (f_out == NULL) f_out = stdout;
    va_list args;
    va_start(args, format);
    fprintf(f_out, "    ");
    vfprintf(f_out, format, args);
    fprintf(f_out, "\n");
    va_end(args);
}

void emit_raw_decl(const char *format, ...) {
    if (f_out == NULL) f_out = stdout;
    va_list args;
    va_start(args, format);
    vfprintf(f_out, format, args);
    fprintf(f_out, "\n");
    va_end(args);
}

/* Stacks for Control Flow Labels */
int if_else_stack[500];
int if_exit_stack[500];
int if_stack_top = -1;

void push_if_labels(int else_lbl, int exit_lbl) {
    if_stack_top++;
    if_else_stack[if_stack_top] = else_lbl;
    if_exit_stack[if_stack_top] = exit_lbl;
}

int peek_if_else() {
    return if_else_stack[if_stack_top];
}

int peek_if_exit() {
    return if_exit_stack[if_stack_top];
}

void pop_if_labels() {
    if_stack_top--;
}

int while_begin_stack[500];
int while_exit_stack[500];
int while_stack_top = -1;

void push_while_labels(int begin_lbl, int exit_lbl) {
    while_stack_top++;
    while_begin_stack[while_stack_top] = begin_lbl;
    while_exit_stack[while_stack_top] = exit_lbl;
}

int peek_while_begin() {
    return while_begin_stack[while_stack_top];
}

int peek_while_exit() {
    return while_exit_stack[while_stack_top];
}

void pop_while_labels() {
    while_stack_top--;
}

const char* get_java_type_name(SymbolType type) {
    if (type == TYPE_INTEGER) return "int";
    if (type == TYPE_BOOLEAN) return "int";
    if (type == TYPE_STRING) return "java.lang.String";
    if (type == TYPE_REAL) return "double";
    return "void";
}
%}

%union {
    int i_val;
    double r_val;
    char *s_val;
    SymbolType type;
    TypeList *params;
    ExprAttr attr;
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

%type <type> type 
%type <attr> expression
%type <attr> optional_var_init
%type <params> expression_list
%%

/* Program Structure: Entry point and overall structure of the Delphi- program */
program:
    PROGRAM ID {
        /* Establish the global lexical scope and register the program name */
        push_scope();
        insert_symbol($2, CLASS_FUNC, TYPE_VOID);
        push_name($2);

        /* Open the target Jasmin file named after the program */
        current_class_name = strdup($2);
        char filename[256];
        sprintf(filename, "%s.j", $2);
        f_out = fopen(filename, "w");
        if (f_out == NULL) {
            fprintf(stderr, "Error: Could not open file %s for writing\n", filename);
            exit(1);
        }

        /* Emit JVM class declaration and open class braces */
        emit_raw_decl("class %s", $2);
        emit_raw_decl("{");
        
        /* Initialize register allocator, reserving slot 0 for main arguments */
        next_local_index = 1;
        in_method = 0;
    } ';' 
    declarations
    subprogram_declarations {
        /* Transition into method-level code generation for the main method body */
        in_main = 1;
        in_method = 1;
        emit_decl("method public static void main(java.lang.String[])");
        emit_decl("max_stack 15");
        emit_decl("max_locals 15");
        emit_raw_decl("    {");
    }
    compound_statement_no_pop
    ID {
        /* Verify that program start and end identifier names match */
        char *start_id = pop_name();
        if (strcmp(start_id, $9) != 0) {
            fprintf(stderr, "Semantic Error: Program end ID '%s' does not match start ID '%s'.\n", $9, start_id);
        }
        free(start_id);
        
        /* Tear down lexical scopes and release local resources */
        dump();
        pop_scope();

        /* Emit void return, close main method body, and close class declaration */
        emit("return");
        emit_raw_decl("    }");
        emit_raw_decl("}");
        fclose(f_out);
        f_out = NULL;
        in_main = 0;
        in_method = 0;
    }
    '.'
    ;
    ;

/* Declarations */
declarations:
    declarations const_item
    | declarations var_item
    | /* empty */
    ;

const_item:
    CONST ID '=' expression ';' {
        /* Check that the assigned value is indeed a compile-time constant */
        if (!$4.is_const) {
            fprintf(stderr, "Semantic Error: Constant expression required for '%s' at line %d.\n", $2, linenum);
        }
        Symbol *s = insert_symbol($2, CLASS_CONST, $4.type);
        if (s) s->val = $4.val;
    }
    ;

var_item:
    VAR identifier_list ':' type optional_var_init ';' {
        /* Process all identifiers defined in a single declaration line */
        for (int i = 0; i < id_count; i++) {
            Symbol *s = insert_symbol(id_buffer[i], CLASS_VAR, $4);
            if (s) {
                /* If type is specified, validate that the initialization value matches the variable type */
                if ($5.type != TYPE_VOID) {
                    if ($4 != $5.type && !($4 == TYPE_REAL && $5.type == TYPE_INTEGER)) {
                        fprintf(stderr, "Semantic Error: Type mismatch in initialization of '%s' at line %d.\n", s->name, linenum);
                    }
                }
                if (is_array_decl) {
                    s->array_start = cur_array_start;
                    s->array_end = cur_array_end;
                    s->array_type = $4;
                }
                
                if (current_level == 0 && !in_main) {
                    /* Global variables
                     * Since it's in the global scope, avoid using "instruction." */
                    if ($5.type != TYPE_VOID) {
                        if ($5.type == TYPE_BOOLEAN) {
                            emit_decl("field static int %s = %d", s->name, $5.val.b_val);
                        } else if ($5.type == TYPE_STRING) {
                            emit_decl("field static java.lang.String %s", s->name);
                        } else {
                            emit_decl("field static int %s = %d", s->name, $5.val.i_val);
                        }
                    } else {
                        if (s->type == TYPE_STRING) {
                            emit_decl("field static java.lang.String %s", s->name);
                        } else {
                            emit_decl("field static int %s", s->name);
                        }
                    }
                } else {
                    /* Local variables */
                    s->local_index = next_local_index++;
                    if ($5.type != TYPE_VOID) {
                        /* Copy initial value on stack for chained assignments, then store in local slot */
                        if (i < id_count - 1) {
                            emit("dup");
                        }
                        if (s->type == TYPE_STRING) {
                            emit("astore %d", s->local_index);
                        } else {
                            emit("istore %d", s->local_index);
                        }
                    }
                }
            }
        }
        clear_buffer();
        is_array_decl = 0;
    }
    ;

optional_var_init:
    '=' expression { $$ = $2; }
    | /* empty */ { $$.type = TYPE_VOID; $$.is_const = 0; }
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
    | ARRAY '[' INT_LIT ',' INT_LIT ']' OF type { 
        $$ = $8; 
        is_array_decl = 1;
        cur_array_start = $3;
        cur_array_end = $5;
    }
    ;

/* Subprograms */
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
        /* Verify consistency between the subprogram start and end identifiers */
        char *start_id = pop_name();
        if (strcmp(start_id, $4) != 0) {
            fprintf(stderr, "Semantic Error: Subprogram end ID '%s' does not match start ID '%s' at line %d.\n", $4, start_id, linenum);
        }
        
        /* Emit matching return instructions: void return for procedures, ireturn for functions */
        Symbol *s = lookup_symbol(start_id);
        if (s && s->class == CLASS_PROC) {
            emit("return");
        } else {
            emit("ireturn");
        }
        
        /* Close the subprogram method braces, restore lexical scope state, and disable method emission */
        emit_raw_decl("    }");
        free(start_id);
        dump();
        pop_scope();
        in_method = 0;
    }
    ;

subprogram_head:
    FUNCTION ID { 
        /* Pre-register function, set local register allocator start, and open method scope */
        last_func = insert_symbol($2, CLASS_FUNC, TYPE_VOID);
        push_name($2);
        push_scope();
        next_local_index = 0;
        in_method = 1;
    } formal_args ':' type ';' { 
        /* Register true return type and formal parameters list on function symbol */
        if (last_func) {
            last_func->type = $6;
            for (int i = param_count - 1; i >= 0; i--) {
                last_func->params = create_type_node(param_buffer[i], last_func->params);
            }
        }
        
        /* Construct the JVM signature mapping formal parameters to descriptors */
        char sig[1024] = "";
        for (int i = 0; i < param_count; i++) {
            if (i > 0) strcat(sig, ", ");
            strcat(sig, get_java_type_name(param_buffer[i]));
        }
        
        /* Emit the function method header with stack and register limits */
        emit_decl("method public static %s %s(%s)", get_java_type_name($6), $2, sig);
        emit_decl("max_stack 15");
        emit_decl("max_locals 15");
        emit_raw_decl("    {");

        param_count = 0;
    }
    | PROCEDURE ID { 
        /* Pre-register procedure, set local register allocator start, and open method scope */
        last_func = insert_symbol($2, CLASS_PROC, TYPE_VOID);
        push_name($2);
        push_scope(); 
        next_local_index = 0;
        in_method = 1;
    } formal_args ';' { 
        /* Register formal parameters list on procedure symbol */
        if (last_func) {
            for (int i = param_count - 1; i >= 0; i--) {
                last_func->params = create_type_node(param_buffer[i], last_func->params);
            }
        }

        /* Construct the JVM signature mapping formal parameters to descriptors */
        char sig[1024] = "";
        for (int i = 0; i < param_count; i++) {
            if (i > 0) strcat(sig, ", ");
            strcat(sig, get_java_type_name(param_buffer[i]));
        }
        
        /* Emit the procedure method header with stack and register limits */
        emit_decl("method public static void %s(%s)", $2, sig);
        emit_decl("max_stack 15");
        emit_decl("max_locals 15");
        emit_raw_decl("    {");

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
            Symbol *s = insert_symbol(id_buffer[i], CLASS_PARAM, $3);
            if (s) {
                s->local_index = next_local_index++;
            }
            add_param_type($3);
        }
        clear_buffer();
    }
    ;

identifier_list_param:
    ID { add_to_buffer($1); }
    | identifier_list_param ',' ID { add_to_buffer($3); }
    ;

/* Statements (Separator Model) */
compound_statement:
    BEGIN_ { push_scope(); }
    declarations
    statement_list
    END { dump(); pop_scope(); }
    ;

compound_statement_no_pop:
    BEGIN_
    declarations
    statement_list
    END
    ;

statement_list:
    statement_list statement
    | /* empty */
    ;

statement:
    simple_stmt opt_semi
    | struct_stmt opt_semi
    | ';'
    ;

opt_semi:
    ';'
    | /* empty */
    ;

simple_stmt:
    assignment_stmt     /* Assignment statements (ID := expr) */
    | proc_invocation   /* Procedure calls */
    | read_stmt          /* Input statements */
    | write_stmt         /* Output statements */
    | return_stmt        /* Function/Procedure return */
    ;

/* Assignment Statement: Handles scalar and array indexing assignments with type checking */
assignment_stmt:
    ID ASSIGN expression { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        if (s) {
            /* Guard against reassigning constants and direct array bindings */
            if (s->class == CLASS_CONST) {
                fprintf(stderr, "Semantic Error: Constant '%s' cannot be reassigned at line %d.\n", $1, linenum);
            }
            if (s->array_type != TYPE_VOID) {
                fprintf(stderr, "Semantic Error: '%s' is an array at line %d.\n", $1, linenum);
            }
            if (s->type != $3.type && !(s->type == TYPE_REAL && $3.type == TYPE_INTEGER)) {
                fprintf(stderr, "Semantic Error: Type mismatch in assignment to '%s' at line %d.\n", $1, linenum);
            }
            
            /* Store the evaluated expression value from stack top into register or static field */
            if (s->local_index >= 0) {
                if (s->type == TYPE_STRING) {
                    emit("astore %d", s->local_index);
                } else {
                    emit("istore %d", s->local_index);
                }
            } else {
                if (s->type == TYPE_STRING) {
                    emit("putstatic java.lang.String %s.%s", current_class_name, s->name);
                } else {
                    emit("putstatic int %s.%s", current_class_name, s->name);
                }
            }
        }
    }
    | ID '[' expression ']' ASSIGN expression { 
        check_id($1); 
        if ($3.type != TYPE_INTEGER) {
            fprintf(stderr, "Semantic Error: Array index must be integer at line %d.\n", linenum);
        }
        Symbol *s = lookup_symbol($1);
        if (s) {
            if (s->array_type == TYPE_VOID) {
                fprintf(stderr, "Semantic Error: '%s' is not an array at line %d.\n", $1, linenum);
            }
            if (s->class == CLASS_CONST) {
                fprintf(stderr, "Semantic Error: Constant '%s' cannot be reassigned at line %d.\n", $1, linenum);
            }
            if (s->type != $6.type && !(s->type == TYPE_REAL && $6.type == TYPE_INTEGER)) {
                fprintf(stderr, "Semantic Error: Type mismatch in array assignment to '%s' at line %d.\n", $1, linenum);
            }
        }
    }
    ;

proc_invocation:
    ID '(' expression_list ')' { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        if (s) {
            /* Standalone statement invocations must strictly be procedures, not functions */
            if (s->class != CLASS_PROC && s->class != CLASS_FUNC) {
                fprintf(stderr, "Semantic Error: '%s' is not a function/procedure at line %d.\n", $1, linenum);
            } else if (s->class == CLASS_FUNC) {
                fprintf(stderr, "Semantic Error: Only procedures can be called as statements, but '%s' is a function at line %d.\n", $1, linenum);
            }
            
            /* Build JVM method signature parameter descriptors dynamically */
            char sig[1024] = "";
            TypeList *curr = s->params;
            while (curr) {
                if (strlen(sig) > 0) strcat(sig, ", ");
                strcat(sig, get_java_type_name(curr->type));
                curr = curr->next;
            }
            
            /* Emit static call signature referencing the class and target method */
            emit("invokestatic void %s.%s(%s)", current_class_name, s->name, sig);
        }
        check_params($1, $3);
    }
    | ID { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        if (s) {
            if (s->class != CLASS_PROC && s->class != CLASS_FUNC) {
                fprintf(stderr, "Semantic Error: '%s' is not a function/procedure at line %d.\n", $1, linenum);
            } else if (s->class == CLASS_FUNC) {
                fprintf(stderr, "Semantic Error: Only procedures can be called as statements, but '%s' is a function at line %d.\n", $1, linenum);
            }
            
            /* Invoke procedure with empty arguments */
            emit("invokestatic void %s.%s()", current_class_name, s->name);
        }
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
    WRITE expression {
        /* Print expression: load PrintStream reference, swap, and call print() */
        emit("getstatic java.io.PrintStream java.lang.System.out");
        emit("swap");
        emit("invokevirtual void java.io.PrintStream.print(%s)", get_java_type_name($2.type));
    }
    | WRITE '(' expression_list ')' {
        if ($3 != NULL) {
            emit("getstatic java.io.PrintStream java.lang.System.out");
            /* TODO: This is a serious bug; swapping "var1, var2, func" won't have the intended effect,
             * though project 3 won't reach this point for now. */
            emit("swap");
            emit("invokevirtual void java.io.PrintStream.print(%s)", get_java_type_name($3->type));
        }
    }
    | WRITELN expression {
        /* Print line expression: load PrintStream reference, swap, and call println() */
        emit("getstatic java.io.PrintStream java.lang.System.out");
        emit("swap");
        emit("invokevirtual void java.io.PrintStream.println(%s)", get_java_type_name($2.type));
    }
    | WRITELN '(' expression_list ')' {
        /* TODO: This is a serious bug; swapping "var1, var2, func" won't have the intended effect,
         * though project 3 won't reach this point for now. */
        if ($3 == NULL) {
            /* Print newline only */
            emit("getstatic java.io.PrintStream java.lang.System.out");
            emit("invokevirtual void java.io.PrintStream.println()");
        } else {
            /* Print expression with newline */
            emit("getstatic java.io.PrintStream java.lang.System.out");
            emit("swap");
            emit("invokevirtual void java.io.PrintStream.println(%s)", get_java_type_name($3->type));
        }
    }
    ;

return_stmt:
    RETURN {
        if (last_func && last_func->type != TYPE_VOID) {
            fprintf(stderr, "Semantic Error: Function '%s' must return a value at line %d.\n", last_func->name, linenum);
        }
        emit("return");
    }
    | RETURN expression {
        if (last_func) {
            if (last_func->class == CLASS_PROC) {
                fprintf(stderr, "Semantic Error: Procedure '%s' cannot return a value at line %d.\n", last_func->name, linenum);
            } else if (last_func->type != $2.type && !(last_func->type == TYPE_REAL && $2.type == TYPE_INTEGER)) {
                fprintf(stderr, "Semantic Error: Return type mismatch for function '%s' at line %d.\n", last_func->name, linenum);
            }
        }
        /* Emits ireturn since functions return int-compatible boolean/integer types */
        emit("ireturn");
    }
    ;

/* Structured Statements: Handles control flow and blocks */
struct_stmt:
    compound_statement  /* begin...end blocks */
    | if_stmt           /* if-then-else conditionals */
    | while_stmt        /* while-do loops */
    | for_stmt          /* for loops */
    | repeat_stmt       /* repeat-until loops */
    ;

if_header:
    /* Typically, it should be !else to skip it.
     * However, since yacc handle code linearly, doing so is much easier to implement */
    IF expression THEN {
        if ($2.type != TYPE_BOOLEAN) fprintf(stderr, "Semantic Error: IF condition must be boolean at line %d.\n", linenum);
        
        /* If condition is false (0), jump to else target branch. Push labels onto stacks. */
        int l_else = get_new_label();
        int l_exit = get_new_label();
        emit("ifeq L%d", l_else);
        push_if_labels(l_else, l_exit);
    }
    ;

if_stmt:
    /* Equals to `if_header statement {` without warnings */
    if_header statement %prec IF_WITHOUT_ELSE {
        /* Resolve the target label for the false/else branch */
        int l_else = peek_if_else();
        emit_raw("L%d:", l_else);
        pop_if_labels();
    }
    | if_header statement ELSE {
        /* Emit unconditional exit jump at end of true branch, then place else target label */
        int l_else = peek_if_else();
        int l_exit = peek_if_exit();
        emit("goto L%d", l_exit);
        emit_raw("L%d:", l_else);
    } statement {
        /* Resolve exit target label at the end of the else branch */
        int l_exit = peek_if_exit();
        emit_raw("L%d:", l_exit);
        pop_if_labels();
    }
    ;

while_stmt:
    WHILE {
        /* Allocate unique loop start and exit labels, then place loop entry target */
        int l_begin = get_new_label();
        int l_exit = get_new_label();
        emit_raw("L%d:", l_begin);
        push_while_labels(l_begin, l_exit);
    } expression DO {
        if ($3.type != TYPE_BOOLEAN) fprintf(stderr, "Semantic Error: WHILE condition must be boolean at line %d.\n", linenum);
        
        /* Jump to exit label if condition evaluates to false (0) */
        int l_exit = peek_while_exit();
        emit("ifeq L%d", l_exit);
    } statement {
        /* Repeat cycle by jumping back to loop entry, then place exit label target */
        int l_begin = peek_while_begin();
        int l_exit = peek_while_exit();
        emit("goto L%d", l_begin);
        emit_raw("L%d:", l_exit);
        pop_while_labels();
    }
    ;

for_stmt:
    FOR ID ASSIGN expression {
        check_id($2);
        if ($4.type != TYPE_INTEGER) {
            fprintf(stderr, "Semantic Error: FOR loop bound must be integer at line %d.\n", linenum);
        }
        Symbol *s = lookup_symbol($2);
        if (s) {
            if (s->type != TYPE_INTEGER) {
                fprintf(stderr, "Semantic Error: FOR loop variable must be integer at line %d.\n", linenum);
            }
            
            /* Initialize the loop control variable with the start bound expression */
            if (s->local_index >= 0) {
                emit("istore %d", s->local_index);
            } else {
                emit("putstatic int %s.%s", current_class_name, s->name);
            }
        }
        
        /* Place the loop entry label target and record boundary targets */
        int l_begin = get_new_label();
        int l_exit = get_new_label();
        emit_raw("L%d:", l_begin);
        push_while_labels(l_begin, l_exit);
    } TO expression DO {
        if ($7.type != TYPE_INTEGER) {
            fprintf(stderr, "Semantic Error: FOR loop bound must be integer at line %d.\n", linenum);
        }
        Symbol *s = lookup_symbol($2);
        if (s) {
            /* Load loop control variable value onto the operand stack */
            if (s->local_index >= 0) {
                emit("iload %d", s->local_index);
            } else {
                emit("getstatic int %s.%s", current_class_name, s->name);
            }
        }
        
        /* Compare index against limit bound by subtraction. Exit loop if index > limit (isub > 0).
         * This's what the stack looks like rn: [..., index, limit], what we want is "if (index - limit >= 0) then_exit",
         * so we have to swap them. */
        emit("swap");
        emit("isub");
        int l_exit = peek_while_exit();
        /* TODO: change this to `iflt` */
        emit("ifgt L%d", l_exit);
    } statement {
        Symbol *s = lookup_symbol($2);
        if (s) {
            /* Increment loop control variable by constant value 1 */
            if (s->local_index >= 0) {
                emit("iload %d", s->local_index);
                emit("sipush 1");
                emit("iadd");
                emit("istore %d", s->local_index);
            } else {
                emit("getstatic int %s.%s", current_class_name, s->name);
                emit("sipush 1");
                emit("iadd");
                emit("putstatic int %s.%s", current_class_name, s->name);
            }
        }
        
        /* Repeat cycle by jumping back to loop entry, then place exit label target */
        int l_begin = peek_while_begin();
        int l_exit = peek_while_exit();
        emit("goto L%d", l_begin);
        emit_raw("L%d:", l_exit);
        pop_while_labels();
    }
    ;

repeat_stmt:
    REPEAT {
        /* Allocate and place loop entry label target */
        int l_begin = get_new_label();
        emit_raw("L%d:", l_begin);
        push_while_labels(l_begin, -1);
    } statement_list UNTIL expression {
        if ($5.type != TYPE_BOOLEAN) fprintf(stderr, "Semantic Error: UNTIL condition must be boolean at line %d.\n", linenum);
        
        /* Jump back to loop entry target if the condition top evaluations to false (0) */
        int l_begin = peek_while_begin();
        emit("ifeq L%d", l_begin);
        pop_while_labels();
    }
    ;

/* Expressions */
expression_list:
    expression { $$ = create_type_node($1.type, NULL); }
    | expression_list ',' expression { 
        TypeList *curr = $1;
        while (curr->next) curr = curr->next;
        curr->next = create_type_node($3.type, NULL);
        $$ = $1;
    }
    | /* empty */ { $$ = NULL; }
    ;

expression:
    INT_LIT { 
        $$.type = TYPE_INTEGER; 
        $$.is_const = 1; 
        $$.val.i_val = $1; 
        
        /* Load integer literal value onto JVM stack using sipush */
        emit("sipush %d", $1);
    }
    | REAL_LIT { 
        $$.type = TYPE_REAL; 
        $$.is_const = 1; 
        $$.val.r_val = $1; 
    }
    | STR_LIT { 
        $$.type = TYPE_STRING; 
        $$.is_const = 1; 
        $$.val.s_val = strdup($1); 
        
        /* Load string reference using ldc */
        emit("ldc \"%s\"", $1);
    }
    | TRUE { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 1; 
        $$.val.b_val = 1; 
        
        /* Load true boolean flag value 1 using iconst_1 */
        emit("iconst_1");
    }
    | FALSE { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 1; 
        $$.val.b_val = 0; 
        
        /* Load false boolean flag value 0 using iconst_0 */
        emit("iconst_0");
    }
    | ID { 
        check_id($1); 
        Symbol *s = lookup_symbol($1);
        if (s) {
            if (s->array_type != TYPE_VOID) {
                fprintf(stderr, "Semantic Error: '%s' is an array at line %d.\n", $1, linenum);
            }
            $$.type = s->type;
            if (s->class == CLASS_CONST) {
                /* For constants, we've already know the value during compile-time. So just hardcode it. */
                $$.is_const = 1;
                $$.val = s->val;
                if (s->type == TYPE_BOOLEAN) {
                    emit("iconst_%d", s->val.b_val ? 1 : 0);
                } else if (s->type == TYPE_STRING) {
                    emit("ldc \"%s\"", s->val.s_val);
                } else {
                    emit("sipush %d", s->val.i_val);
                }
            } else {
                $$.is_const = 0;
                if (s->local_index >= 0) {
                    /* Load value from JVM local register: aload for String, iload for integers/booleans */
                    if (s->type == TYPE_STRING) {
                        emit("aload %d", s->local_index);
                    } else {
                        emit("iload %d", s->local_index);
                    }
                } else {
                    /* Load value from JVM static field: getstatic for String or integers/booleans */
                    if (s->type == TYPE_STRING) {
                        emit("getstatic java.lang.String %s.%s", current_class_name, s->name);
                    } else {
                        emit("getstatic int %s.%s", current_class_name, s->name);
                    }
                }
            }
        } else {
            $$.type = TYPE_VOID;
            $$.is_const = 0;
        }
    }
    | ID '[' expression ']' { 
        /* proj3.pdf does not say that we need to use arrays */
        check_id($1); 
        if ($3.type != TYPE_INTEGER) {
            fprintf(stderr, "Semantic Error: Array index must be integer at line %d.\n", linenum);
        }
        Symbol *s = lookup_symbol($1);
        if (s) {
            if (s->array_type == TYPE_VOID) {
                fprintf(stderr, "Semantic Error: '%s' is not an array at line %d.\n", $1, linenum);
            }
            $$.type = s->type; 
        } else {
            $$.type = TYPE_VOID;
        }
        $$.is_const = 0;
    }
    | ID '(' expression_list ')' { 
        check_id($1); 
        check_params($1, $3);
        Symbol *s = lookup_symbol($1);
        if (s) {
            if (s->class != CLASS_PROC && s->class != CLASS_FUNC) {
                fprintf(stderr, "Semantic Error: '%s' is not a function/procedure at line %d.\n", $1, linenum);
            } else if (s->class == CLASS_PROC) {
                fprintf(stderr, "Semantic Error: Procedure '%s' used in expression at line %d.\n", $1, linenum);
            }
            $$.type = s->type;
            
            /* Build JVM method signature parameter descriptors dynamically */
            char sig[1024] = "";
            TypeList *curr = s->params;
            while (curr) {
                if (strlen(sig) > 0) strcat(sig, ", ");
                strcat(sig, get_java_type_name(curr->type));
                curr = curr->next;
            }
            
            /* Emit static call signature and push the returned method result onto stack */
            emit("invokestatic %s %s.%s(%s)", get_java_type_name(s->type), current_class_name, s->name, sig);
        } else {
            $$.type = TYPE_VOID;
        }
        $$.is_const = 0;
    }
    | '(' expression ')' { $$ = $2; }
    | '-' expression %prec UMINUS { 
        $$ = $2; 
        $$.is_const = 0;
        
        /* Negate the integer value on stack top using ineg */
        emit("ineg");
    }
    | NOT expression { 
        if ($2.type != TYPE_BOOLEAN) {
            fprintf(stderr, "Semantic Error: Logical operator requires boolean operand at line %d.\n", linenum);
        }
        $$ = $2; 
        $$.type = TYPE_BOOLEAN;
        $$.is_const = 0;
        
        /* Invert boolean flag on stack top by performing logical XOR with constant 1. How smart xD! */
        emit("iconst_1");
        emit("ixor");
    }
    | expression '+' expression { 
        $$.type = ($1.type == TYPE_REAL || $3.type == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER);
        $$.is_const = 0;
        
        /* Perform integer addition using iadd */
        emit("iadd");
    }
    | expression '-' expression { 
        $$.type = ($1.type == TYPE_REAL || $3.type == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER);
        $$.is_const = 0;
        
        /* Perform integer subtraction using isub */
        emit("isub");
    }
    | expression '*' expression { 
        $$.type = ($1.type == TYPE_REAL || $3.type == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER);
        $$.is_const = 0;
        
        /* Perform integer multiplication using imul */
        emit("imul");
    }
    | expression '/' expression { 
        $$.type = ($1.type == TYPE_REAL || $3.type == TYPE_REAL ? TYPE_REAL : TYPE_INTEGER);
        $$.is_const = 0;
        
        /* Perform integer division using idiv */
        emit("idiv");
    }
    | expression MOD expression { 
        $$.type = TYPE_INTEGER; 
        $$.is_const = 0;
        
        /* Perform integer modulo/remainder operation using irem */
        emit("irem");
    }
    /* TODO: optimize conditions for constants */
    | expression '<' expression { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Subtract the operands, then conditionally branch if the difference is negative (< 0) */
        emit("isub");
        int l1 = get_new_label();
        int l2 = get_new_label();
        emit("iflt L%d", l1);
        emit("iconst_0");
        emit("goto L%d", l2);
        emit_raw("L%d:", l1);
        emit("iconst_1");
        emit_raw("L%d:", l2);
    }
    | expression LE expression { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Subtract the operands, then conditionally branch if the difference is <= 0 */
        emit("isub");
        int l1 = get_new_label();
        int l2 = get_new_label();
        emit("ifle L%d", l1);
        emit("iconst_0");
        emit("goto L%d", l2);
        emit_raw("L%d:", l1);
        emit("iconst_1");
        emit_raw("L%d:", l2);
    }
    | expression '=' expression { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Subtract the operands, then conditionally branch if the difference is equal to 0 */
        emit("isub");
        int l1 = get_new_label();
        int l2 = get_new_label();
        emit("ifeq L%d", l1);
        emit("iconst_0");
        emit("goto L%d", l2);
        emit_raw("L%d:", l1);
        emit("iconst_1");
        emit_raw("L%d:", l2);
    }
    | expression GE expression { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Subtract the operands, then conditionally branch if the difference is >= 0 */
        emit("isub");
        int l1 = get_new_label();
        int l2 = get_new_label();
        emit("ifge L%d", l1);
        emit("iconst_0");
        emit("goto L%d", l2);
        emit_raw("L%d:", l1);
        emit("iconst_1");
        emit_raw("L%d:", l2);
    }
    | expression '>' expression { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Subtract the operands, then conditionally branch if the difference is positive (> 0) */
        emit("isub");
        int l1 = get_new_label();
        int l2 = get_new_label();
        emit("ifgt L%d", l1);
        emit("iconst_0");
        emit("goto L%d", l2);
        emit_raw("L%d:", l1);
        emit("iconst_1");
        emit_raw("L%d:", l2);
    }
    | expression NE expression { 
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Subtract the operands, then conditionally branch if the difference is non-zero */
        emit("isub");
        int l1 = get_new_label();
        int l2 = get_new_label();
        emit("ifne L%d", l1);
        emit("iconst_0");
        emit("goto L%d", l2);
        emit_raw("L%d:", l1);
        emit("iconst_1");
        emit_raw("L%d:", l2);
    }
    | expression AND expression { 
        if ($1.type != TYPE_BOOLEAN || $3.type != TYPE_BOOLEAN) {
            fprintf(stderr, "Semantic Error: Logical operator requires boolean operand at line %d.\n", linenum);
        }
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Perform bitwise AND using iand */
        emit("iand");
    }
    | expression OR expression { 
        if ($1.type != TYPE_BOOLEAN || $3.type != TYPE_BOOLEAN) {
            fprintf(stderr, "Semantic Error: Logical operator requires boolean operand at line %d.\n", linenum);
        }
        $$.type = TYPE_BOOLEAN; 
        $$.is_const = 0;
        
        /* Perform bitwise OR using ior */
        emit("ior");
    }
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
        dump();
        pop_scope();
        printf("\nParsing successful!\n");
    }
    return 0;
}
