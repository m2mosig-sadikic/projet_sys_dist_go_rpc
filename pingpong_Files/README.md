# Ping-Pong FILE - Mesure des performances I/O réseau

Ce module mesure la **latence** et le **débit** des transferts de fichiers via Go RPC sur Grid5000.

## Principe

```
Node A (Client)                    Node B (Serveur)
     │                                   │
     │  1. Lire fichier (Size bytes)     │
     │  ─────────────────────────────►   │
     │         t1 = time.Now()           │
     │                                   │
     │  2. Envoyer via RPC               │
     │  ─────────────────────────────►   │
     │                                   │  3. Écrire fichier sur disque
     │                                   │
     │  4. Réponse Pong (1 byte)         │
     │  ◄─────────────────────────────   │
     │         t2 = time.Now()           │
     │                                   │
     │  Temps total = t2 - t1            │
```

## Modèle affine

```
T(Size) = L + Size / B

Où:
- L = latence (temps incompressible)
- B = bande passante (bytes/seconde)
- Size = taille du fichier en bytes
```

## Structure du projet

```
pingpong_file/
├── pingpong_file.go      # Code Go du serveur/client
├── go.mod
├── scripts/
│   ├── generate_files.py     # Génère les fichiers de test
│   ├── run_pingpong_file.sh  # Lance les mesures sur G5K
│   └── analyze_results.py    # Analyse et génère les graphiques
├── data/                     # Fichiers de test générés
└── results/                  # Résultats CSV et graphiques
```

## Utilisation sur Grid5000

### 1. Se connecter à Grid5000

```bash
ssh nancy.g5k
```

### 2. Cloner le projet

```bash
git clone <url_gitlab> pingpong_file
cd pingpong_file
```

### 3. Réserver 2 nœuds

```bash
oarsub -I -l nodes=2,walltime=1:00:00
```

### 4. Lancer les mesures

```bash
./scripts/run_pingpong_file.sh nancy $(cat $OAR_NODEFILE | uniq)
```

### 5. Analyser les résultats

```bash
python3 scripts/analyze_results.py results/nancy_gros_*.csv
```

## Sortie

Le script génère:

- **CSV**: `results/{site}_{cluster}_{timestamp}.csv`
  - Colonnes: site, cluster, node_a, node_b, size_bytes, iteration, time_ns, time_ms

- **Graphiques**: `results/pingpong_file_{site}_{cluster}.png`
  - Temps vs Taille (log-log et linéaire)
  - Débit vs Taille
  - Analyse des résidus

- **Modèle**: `results/model_{site}_{cluster}.csv`
  - Paramètres L (latence) et B (bande passante)

## Exemple de résultats

```
MODÈLE AFFINE: T = L + Size/B
==============================================================
  Latence (L)      : 0.523 ms (523.0 µs)
  Bande passante (B): 487.3 MB/s
  R²               : 0.9987
==============================================================

PARAMÈTRES POUR LE MODÈLE THÉORIQUE
==============================================================
  L_file = 0.523 ms
  B_file = 487.3 MB/s

  Utilisez ces valeurs dans compare_theo_exp.py:
    LATENCE_FILE_MS = 0.523
    DEBIT_FILE_MBPS = 487.3
==============================================================
```
