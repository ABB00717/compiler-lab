#ifndef SYMTAB_H
#define SYMTAB_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

/* Symbol Class Definition */
typedef enum {
    CLASS_VAR,
    CLASS_CONST,
    CLASS_FUNC,
    CLASS_PROC,
    CLASS_PARAM
} SymbolClass;

/* Data Type Definition */
typedef enum {
    TYPE_INTEGER,
    TYPE_REAL,
    TYPE_STRING,
    TYPE_BOOLEAN,
    TYPE_VOID
} SymbolType;

/* Parameter Type List */
typedef struct TypeList {
    SymbolType type;
    struct TypeList *next;
} TypeList;

/* Constant Value Union */
typedef union {
    int i_val;
    double r_val;
    char *s_val;
    int b_val;
} SymbolValue;

/* Symbol Structure */
typedef struct Symbol {
    char *name;
    SymbolClass class;
    SymbolType type;
    int scope_level;
    TypeList *params;

    /* Constant value or Array properties */
    SymbolValue val;

    /* Array bounds */
    int array_start;
    int array_end;
    SymbolType array_type;

    /* Symbol index for code generation. If less than 0, it means it's a global
     * variable */
    int local_index;

    struct Symbol *next;
} Symbol;

/* Scope Structure (Stack-based) */
typedef struct Scope {
    Symbol *symbols;
    struct Scope *parent;
    int level;
} Scope;

/* Global state for the active scope */
extern Scope *current_scope;
extern int current_level;

/* Interface functions (snake_case) */
void push_scope();
void pop_scope();
Symbol *insert_symbol(const char *name, SymbolClass cl, SymbolType ty);
Symbol *lookup_symbol(const char *name);
Symbol *lookup_symbol_local(const char *name);
void dump();

#endif
