#include "symtab.h"

Scope *current_scope = NULL;
int current_level = -1;

void push_scope() {
    Scope *new_scope = (Scope *)malloc(sizeof(Scope));
    new_scope->symbols = NULL;
    new_scope->parent = current_scope;
    new_scope->level = ++current_level;
    current_scope = new_scope;
}

void pop_scope() {
    if (current_scope == NULL) return;

    Scope *old_scope = current_scope;
    current_scope = old_scope->parent;
    current_level--;

    // Free all symbols in the popped scope
    Symbol *curr = old_scope->symbols;
    while (curr) {
        Symbol *next = curr->next;
        free(curr->name);
        free(curr);
        curr = next;
    }
    free(old_scope);
}

Symbol *insert_symbol(const char *name, SymbolClass cl, SymbolType ty) {
    // Check for redefinition in the LOCAL scope (case-insensitive)
    if (lookup_symbol_local(name)) {
        fprintf(stderr,
                "Semantic Error: Symbol '%s' is already defined in the current "
                "scope (level %d).\n",
                name, current_level);
        return NULL;
    }

    Symbol *new_sym = (Symbol *)malloc(sizeof(Symbol));
    new_sym->name = strdup(name);
    new_sym->class = cl;
    new_sym->type = ty;
    new_sym->scope_level = current_level;
    new_sym->next = current_scope->symbols;
    current_scope->symbols = new_sym;

    return new_sym;
}

Symbol *lookup_symbol(const char *name) {
    Scope *scope = current_scope;
    while (scope) {
        Symbol *curr = scope->symbols;
        while (curr) {
            // Case-insensitive comparison as per Delphi specs
            if (strcasecmp(curr->name, name) == 0) {
                return curr;
            }
            curr = curr->next;
        }
        scope = scope->parent;  // Move to parent scope
    }
    return NULL;
}

Symbol *lookup_symbol_local(const char *name) {
    if (current_scope == NULL) return NULL;

    Symbol *curr = current_scope->symbols;
    while (curr) {
        if (strcasecmp(curr->name, name) == 0) {
            return curr;
        }
        curr = curr->next;
    }
    return NULL;
}
