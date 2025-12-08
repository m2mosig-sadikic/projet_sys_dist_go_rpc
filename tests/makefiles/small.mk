A:
	echo "A" > A.txt

B: A
	echo "B" > B.txt

C: B
	echo "C" > C.txt
