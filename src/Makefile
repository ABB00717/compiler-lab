FILE = main.l
NAME = $(basename $(FILE))

run: $(NAME)
	./$(NAME)

$(NAME): lex.yy.c
	cc -o $(NAME) -O lex.yy.c -ll

lex.yy.c: $(FILE)
	lex $(FILE)

clean:
	rm -f lex.yy.c $(NAME)
