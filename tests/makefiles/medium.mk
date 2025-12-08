A:
	echo "A" > A.txt

B: A
	echo "B" > B.txt

C: A
	echo "C" > C.txt

D: B C
	echo "D" > D.txt

E: C
	echo "E" > E.txt

F: D E
	echo "F" > F.txt

G: F
	echo "G" > G.txt

H: E
	echo "H" > H.txt

I: H G
	echo "I" > I.txt

J: I
	echo "J" > J.txt
