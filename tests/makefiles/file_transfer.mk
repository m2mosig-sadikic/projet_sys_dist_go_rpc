A:
	echo "Contenu A" > A.txt

B: A
	echo "B a lu A.txt" > B.txt

C: B
	echo "C final" > C.txt
