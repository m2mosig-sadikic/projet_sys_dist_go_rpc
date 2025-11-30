A:
	echo "A exécuté"

B: A
	echo "B exécuté"

C: A
	echo "C exécuté"

D: B C
	echo "D exécuté"
