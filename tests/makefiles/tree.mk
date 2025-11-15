# Dépendances en arbre typique

clean:

main.o: main.c defs.h utils.h
	echo "Compiling main"

utils.o: utils.c utils.h
	echo "Compiling utils"

defs.h:
	echo "Generating defs.h"

main.c:
	echo "Generating main.c"

utils.c:
	echo "Generating utils.c"

utils.h:
	echo "Generating utils.h"

app: main.o utils.o
	echo "Linking app"
