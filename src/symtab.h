#ifndef SYMTAB_H
#define SYMTAB_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

typedef enum {
    CLASS_VAR,
    CLASS_CONST,
    CLASS_FUNC,
    CLASS_PROC,
    CLASS_PARAM
} SymbolClass;

typedef enum {
    TYPE_INTEGER,
    TYPE_REAL,
    TYPE_STRING,
    TYPE_BOOLEAN,
    TYPE_VOID
} SymbolType;

typedef struct Symbol {
    char *name;
    SymbolClass class;
    SymbolType type;
    int scope_level;
    struct Symbol *next;
} Symbol;

typedef struct Scope {
    Symbol *symbols;
    struct Scope *parent;
    int level;
} Scope;

extern Scope *current_scope;
extern int current_level;

void push_scope();
void pop_scope();
Symbol* insert_symbol(const char *name, SymbolClass class, SymbolType type);
Symbol* lookup_symbol(const char *name);
Symbol* lookup_symbol_local(const char *name);

#endif
