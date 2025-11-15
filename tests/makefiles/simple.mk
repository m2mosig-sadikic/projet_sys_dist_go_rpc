build.c:
	echo "GEN build.c"

utils.h:
	echo "GEN utils.h"

build.o: build.c utils.h
	echo "Compilation simulée"

