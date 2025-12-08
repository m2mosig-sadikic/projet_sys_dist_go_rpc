#!/bin/bash
set -e

echo "[INFO] Répertoire courant : $(pwd)"

# 1) S'assurer que Go est dans le PATH (si tu l'as installé dans $HOME/go)
export PATH="$HOME/go/bin:$PATH"

# 2) Compilation du binaire
echo "[INFO] Compilation de bench_launcher..."
go build -o bench_launcher cmd/bench_launcher/main.go

# 3) Lancement du benchmark
echo "[INFO] Exécution du benchmark..."
./bench_launcher

echo "[INFO] Terminé. Résultats dans launcher_results.csv"
ls -lh launcher_results.csv

