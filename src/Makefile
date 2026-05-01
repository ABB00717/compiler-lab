CC = gcc
LEX = lex
YACC = yacc
YFLAGS = -d
LIBS = -lfl

all: parser

parser: y.tab.c symtab.o
	$(CC) -o parser y.tab.c symtab.o $(LIBS)

symtab.o: symtab.c symtab.h
	$(CC) -c symtab.c

y.tab.c y.tab.h: parser.y lex.yy.c
	$(YACC) $(YFLAGS) parser.y

lex.yy.c: main.l
	$(LEX) main.l

clean:
	rm -f parser lex.yy.c y.tab.c y.tab.h symtab.o
