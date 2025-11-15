# Dépendances en chaîne simple

A:
	echo "A built"

B: A
	echo "B built"

C: B
	echo "C built"

D: C
	echo "D built"

E: D
	echo "E built"
