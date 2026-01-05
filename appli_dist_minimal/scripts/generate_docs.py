#!/usr/bin/env python3
"""
Générateur de fichiers de test pour Makefile Distribué
Génère 20 fichiers texte de tailles croissantes (50KB à 500KB)
"""

import os
import sys
import random
import string
from pathlib import Path
import argparse

def generate_word(length=None):
    """Génère un mot aléatoire"""
    if length is None:
        length = random.randint(3, 8)
    return ''.join(random.choices(string.ascii_lowercase, k=length))

def generate_line(words_per_line=10):
    """Génère une ligne de texte"""
    words = [generate_word() for _ in range(words_per_line)]
    return ' '.join(words) + '\n'

def generate_file(filepath, size_kb):
    """Génère un fichier de taille spécifiée"""
    size_bytes = size_kb * 1024
    written = 0
    line_count = 0
    
    with open(filepath, 'w') as f:
        while written < size_bytes:
            line = generate_line(10)
            f.write(line)
            written += len(line.encode('utf-8'))
            line_count += 1
    
    actual_size = filepath.stat().st_size
    return actual_size, line_count

def main():
    parser = argparse.ArgumentParser(description='Générateur de fichiers de test')
    parser.add_argument('-o', '--output', default='../../data/docs',
                        help='Répertoire de sortie (défaut: ../../data/docs)')
    parser.add_argument('-n', '--num-files', type=int, default=20,
                        help='Nombre de fichiers (défaut: 20)')
    parser.add_argument('--seed', type=int, default=None,
                        help='Seed pour reproductibilité')
    
    args = parser.parse_args()
    
    if args.seed is not None:
        random.seed(args.seed)
        print(f"Seed RNG: {args.seed}\n")
    
    # Créer le répertoire de sortie
    output_dir = Path(args.output).resolve()
    output_dir.mkdir(parents=True, exist_ok=True)
    
    print("=" * 60)
    print("  Générateur de fichiers - Makefile Distribué")
    print("=" * 60)
    print(f"✓ Répertoire: {output_dir}\n")
    print(f"Génération de {args.num_files} fichiers...\n")
    
    # Tailles linéairement espacées de 50KB à 500KB
    min_size, max_size = 50, 500
    step = (max_size - min_size) / (args.num_files - 1)
    
    total_size = 0
    
    for i in range(1, args.num_files + 1):
        size_kb = int(min_size + (i - 1) * step)
        filename = f"doc{i}.txt"
        filepath = output_dir / filename
        
        file_size, lines = generate_file(filepath, size_kb)
        total_size += file_size
        
        print(f"✓ {filename:12} {file_size/1024:7.1f} KB ({lines:5} lignes)")
    
    print(f"\n✓ Total: {total_size/(1024*1024):.1f} MB")
    print(f"✓ Fichiers générés: {args.num_files}")
    print(f"\n Génération terminée!")
    
    return 0

if __name__ == '__main__':
    sys.exit(main())
