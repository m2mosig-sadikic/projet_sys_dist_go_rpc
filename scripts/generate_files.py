#!/usr/bin/env python3
"""
Générateur de fichiers de tailles variables pour Ping-Pong FILE
Génère des fichiers de 1 byte à 100 MB pour mesurer latence et débit
"""

import os
import sys
import random
from pathlib import Path

# Tailles à générer (en bytes)
# Progression logarithmique pour couvrir une large plage
SIZES = [
    1,              # 1 B - pour mesurer RTT
    10,             # 10 B
    100,            # 100 B
    1024,           # 1 KB
    10 * 1024,      # 10 KB
    50 * 1024,      # 50 KB (taille min de vos docs)
    100 * 1024,     # 100 KB
    275 * 1024,     # 275 KB (taille moyenne de vos docs)
    500 * 1024,     # 500 KB (taille max de vos docs)
    1024 * 1024,    # 1 MB
    5 * 1024 * 1024,    # 5 MB (taille totale de vos docs)
    10 * 1024 * 1024,   # 10 MB
    50 * 1024 * 1024,   # 50 MB
    100 * 1024 * 1024,  # 100 MB
    200 * 1024 * 1024,  # 200 MB
    400 * 1024 * 1024,  # 500 MB
    1 * 1024 * 1024 * 1024, # 1 GB
    2 * 1024 * 1024 * 1024, # 2 GB
]

def human_size(size_bytes):
    """Convertit une taille en format lisible"""
    if size_bytes < 1024:
        return f"{size_bytes} B"
    elif size_bytes < 1024 * 1024:
        return f"{size_bytes / 1024:.1f} KB"
    else:
        return f"{size_bytes / (1024 * 1024):.1f} MB"

def generate_file(filepath, size_bytes):
    """Génère un fichier de taille exacte avec des données aléatoires"""
    # Utiliser des chunks pour les gros fichiers
    chunk_size = min(size_bytes, 1024 * 1024)  # 1 MB max par chunk
    
    with open(filepath, 'wb') as f:
        remaining = size_bytes
        while remaining > 0:
            write_size = min(remaining, chunk_size)
            f.write(os.urandom(write_size))
            remaining -= write_size
    
    return filepath.stat().st_size

def main():
    # Déterminer le répertoire de sortie
    script_dir = Path(__file__).resolve().parent
    output_dir = script_dir.parent / 'data'
    output_dir.mkdir(parents=True, exist_ok=True)
    
    print("=" * 60)
    print("  Générateur de fichiers pour Ping-Pong FILE")
    print("=" * 60)
    print(f"Répertoire de sortie: {output_dir}\n")
    
    total_size = 0
    files_created = []
    
    for size in SIZES:
        filename = f"pingpong_{size}.bin"
        filepath = output_dir / filename
        
        print(f"Génération: {filename:30} ({human_size(size):>10})...", end=" ", flush=True)
        
        actual_size = generate_file(filepath, size)
        total_size += actual_size
        files_created.append((filename, size))
        
        print("✓")
    
    print()
    print("=" * 60)
    print(f"✓ {len(files_created)} fichiers générés")
    print(f"✓ Taille totale: {human_size(total_size)}")
    print("=" * 60)
    
    # Générer un fichier manifest pour le script de ping-pong
    manifest_path = output_dir / "sizes.txt"
    with open(manifest_path, 'w') as f:
        for filename, size in files_created:
            f.write(f"{size}\n")
    
    print(f"\n✓ Manifest créé: {manifest_path}")
    
    return 0

if __name__ == '__main__':
    sys.exit(main())
