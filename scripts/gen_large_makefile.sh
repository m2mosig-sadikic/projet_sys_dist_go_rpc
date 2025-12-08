#!/bin/bash

OUT=tests/makefiles/large.mk
echo "T1:" > $OUT
echo -e "\techo \"T1\" > T1.txt" >> $OUT
echo "" >> $OUT

for i in $(seq 2 100); do
    prev=$((i-1))
    echo "T$i: T$prev" >> $OUT
    echo -e "\techo \"T$i\" > T$i.txt" >> $OUT
    echo "" >> $OUT
done

echo "Makefile large (100 rules) généré dans $OUT"
