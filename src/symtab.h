#ifndef SYMTAB_H
#define SYMTAB_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

/* Symbol Class Definition */
typedef enum {
    CLASS_VAR,      // Variable
    CLASS_CONST,    // Constant
    CLASS_FUNC,     // Function
    CLASS_PROC,     // Procedure
    CLASS_PARAM     // Parameter
} SymbolClass;

/* Data Type Definition */
typedef enum {
    TYPE_INTEGER,
    TYPE_REAL,
    TYPE_STRING,
    TYPE_BOOLEAN,
    TYPE_VOID
} SymbolType;

/* Symbol Structure */
typedef struct Symbol {
    char *name;             // Lexeme (identifier name)
    SymbolClass class;      // Class (var, const, etc.)
    SymbolType type;        // Type (integer, real, etc.)
    int scope_level;        // Nesting level
    struct Symbol *next;    // Next symbol in the same scope
} Symbol;

/* Scope Structure (Stack-based) */
typedef struct Scope {
    Symbol *symbols;        // Linked list of symbols in this scope
    struct Scope *parent;   // Pointer to the parent scope
    int level;              // Scope level (0 = global)
} Scope;

/* Global state for the active scope */
extern Scope *current_scope;
extern int current_level;

/* Interface functions */

// Pushes a new scope level onto the stack.
void push_scope();

// Pops the current scope level and frees its symbols.
void pop_scope();

// Inserts a new symbol into the current scope.
// Returns NULL if the symbol already exists in the LOCAL scope (redefinition error).
Symbol* insert_symbol(const char *name, SymbolClass cl, SymbolType ty);

// Looks up a symbol starting from the current scope and moving outward.
Symbol* lookup_symbol(const char *name);

// Looks up a symbol only in the current (local) scope.
Symbol* lookup_symbol_local(const char *name);

#endif
