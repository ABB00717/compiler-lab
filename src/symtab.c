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
    if (lookup_symbol_local(name)) {
        fprintf(stderr,
                "Semantic Error: Symbol '%s' already defined (level %d).\n",
                name, current_level);
        return NULL;
    }

    Symbol *new_sym = (Symbol *)malloc(sizeof(Symbol));
    new_sym->name = strdup(name);
    new_sym->class = cl;
    new_sym->type = ty;
    new_sym->scope_level = current_level;
    new_sym->params = NULL;

    /* Initialize new fields */
    new_sym->val.i_val = 0;
    new_sym->array_start = 0;
    new_sym->array_end = 0;
    new_sym->array_type = TYPE_VOID;
    new_sym->local_index = -1;

    new_sym->next = current_scope->symbols;
    current_scope->symbols = new_sym;

    return new_sym;
}

Symbol *lookup_symbol(const char *name) {
    Scope *scope = current_scope;
    while (scope) {
        Symbol *curr = scope->symbols;
        while (curr) {
            if (strcmp(curr->name, name) == 0) {
                return curr;
            }
            curr = curr->next;
        }
        scope = scope->parent;
    }
    return NULL;
}

Symbol *lookup_symbol_local(const char *name) {
    if (current_scope == NULL) return NULL;

    Symbol *curr = current_scope->symbols;
    while (curr) {
        if (strcmp(curr->name, name) == 0) {
            return curr;
        }
        curr = curr->next;
    }
    return NULL;
}

// Dump symbol table
void dump() {
    if (current_scope == NULL) return;
    printf("\n--- Symbol Table (Level %d) ---\n", current_level);
    Symbol *curr = current_scope->symbols;
    if (curr == NULL) {
        printf("(empty)\n");
    }
    while (curr) {
        printf("%-20s", curr->name);
        switch (curr->class) {
            case CLASS_VAR:
                printf(" [VAR]");
                break;
            case CLASS_CONST:
                printf(" [CONST]");
                break;
            case CLASS_FUNC:
                printf(" [FUNC]");
                break;
            case CLASS_PROC:
                printf(" [PROC]");
                break;
            case CLASS_PARAM:
                printf(" [PARAM]");
                break;
        }
        curr = curr->next;
        if (curr) printf("\n");
    }
    printf("\n-------------------------------\n");
}
