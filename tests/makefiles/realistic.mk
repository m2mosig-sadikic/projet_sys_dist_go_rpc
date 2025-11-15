# Exemple plus réaliste (compilation simulée)

clean:

main.c:
	echo "Generating main.c"

math.c:
	echo "Generating math.c"

math.h:
	echo "Generating math.h"

io.c:
	echo "Generating io.c"

io.h:
	echo "Generating io.h"

main.o: main.c io.h math.h
	echo "Compiling main.o"

math.o: math.c math.h
	echo "Compiling math.o"

io.o: io.c io.h
	echo "Compiling io.o"

app: main.o math.o io.o
	echo "Linking app"
