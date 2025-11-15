# Arbre complexe multi-niveaux

A:
	echo "A"

B: A
	echo "B"

C: A
	echo "C"

D: B C
	echo "D"

E: B
	echo "E"

F: D E
	echo "F"

G: D
	echo "G"

H: F G
	echo "H final"
