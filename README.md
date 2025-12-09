# Séance 2 --- Make Séquentiel

Ce module implémente la première partie du projet : une version
**séquentielle** simplifiée de **GNU Make**.
Elle comprend : parsing d'un Makefile, construction d'un DAG, tri
topologique et exécution locale.

------------------------------------------------------------------------

## Architecture du projet

    sysd-make/
    │
    ├── cmd/
    │   └── make_seq/
    │       └── main.go            # Point d’entrée du Make séquentiel
    │
    ├── internal/
    │   ├── parser/
    │   │   └── parser.go          # Parseur du Makefile
    │   ├── graph/
    │   │   ├── graph.go           # Construction du graphe (DAG)
    │   │   └── scheduler.go       # Tri topologique + détection des cycles
    │   ├── types/
    │   │   └── types.go           # Structures : Rule, Node, Graph, Makefile
    │   └── executor/
    │       └── executor.go        # (Optionnel) exécution locale des commandes
    │
    ├── tests/
    │   └── makefiles/             # Makefiles de test
    │       ├── simple.mk
    │       ├── chain.mk
    │       ├── tree.mk
    │       ├── multi_level.mk
    │       ├── realistic.mk
    │       └── cyclic.mk
    │
    └── go.mod

------------------------------------------------------------------------

## Rôle de chaque fichier (dossier `internal/`)

### `internal/types/types.go`

Définit toutes les structures utilisées : 
- `Rule` : règle du Makefile
- `Node` : nœud du DAG
- `Graph` : graphe des règles
- `Makefile` : ensemble des règles parsées

------------------------------------------------------------------------

### `internal/parser/parser.go`

Responsable du parsing : 
- lit un Makefile simplifié
- extrait cibles, dépendances et commandes
- gère la syntaxe et les erreurs
- renvoie un objet `Makefile` structuré

------------------------------------------------------------------------

### `internal/graph/graph.go`

Construit le **DAG** : 
- crée un nœud par cible
- relie les dépendances
- détecte les dépendances sans règle associée
- renvoie une structure `Graph` complète

------------------------------------------------------------------------

### `internal/graph/scheduler.go`

Implémente le **tri topologique** (algorithme de Kahn) : 
- calcule les degrés entrants
- identifie les nœuds disponibles
- génère un ordre d'exécution valide
- détecte les cycles

------------------------------------------------------------------------

### `internal/executor/executor.go` (optionnel)

Permet d'exécuter les commandes via `sh -c` : 
- affichage stdout/stderr
- gestion des erreurs

------------------------------------------------------------------------

## Exécuter le Make Séquentiel

Se placer à la racine du projet :

``` bash
go run cmd/make_seq/main.go <chemin_du_makefile>
```

### Exemple : Makefile simple

``` bash
go run cmd/make_seq/main.go tests/makefiles/simple.mk
```

### Exemple : projet réaliste

``` bash
go run cmd/make_seq/main.go tests/makefiles/realistic.mk
```

### Détection d'un cycle

``` bash
go run cmd/make_seq/main.go tests/makefiles/cyclic.mk
```

================================================================================
# Séance 3 — Implémentation du Make Distribué avec RPC et Transport Automatique
(Travail réalisé pour la séance 3)

Cette phase ajoute une version distribuée de Make, sans NFS, en utilisant
exclusivement RPC pour l’exécution et le transport des fichiers nécessaires entre
workers.

## Fonctionnalités implémentées

### Exécution distribuée avec équilibrage centralisé
- Master distribue les cibles selon un round-robin.
- Workers exécutent les commandes via RPC.
- Graphe et dépendances respectés.

### Transport automatique des fichiers
Contrairement à une approche NFS (non recommandée),
chaque worker dispose d’un répertoire isolé :

    /tmp/sysd_worker_<port>/

Avant d'exécuter une règle :
- le master identifie les dépendances et leur worker d'origine
- il récupère les fichiers via RPC `FetchFile`
- il les pousse au nouveau worker via RPC `SendFile`

Chaque worker travaille ainsi dans son propre espace local.

### Synchronisation des dépendances
Ordre topo respecté :
- une cible est envoyée seulement si toutes ses dépendances sont terminées
- les fichiers associés aux dépendances sont copiés automatiquement

### Fonctionnement observé sur G5K
Exécution réelle sur 3 nœuds :
- master : gros-81
- workers : gros-95 et gros-97

Résultat visible :
- A exécuté sur 8001 → fichier A.txt transféré automatiquement
- B exécuté sur 8002 → dépendances récupérées
- C exécuté sur 8001 → récupération de B.txt

Fichiers finaux vérifiés sur :
- /tmp/sysd_worker_8001
- /tmp/sysd_worker_8002

### Robustesse
- Pas de NFS → pas de contention, pas de corruption
- Isolation complète des workers
- RPC simple et portable

## Architecture distribuée

    internal/distributed/
    ├── master.go      # Ordonnancement, RPC, transport fichiers, synchro
    ├── worker.go      # Exécution, FS local, RPC, réception & envoi fichiers
    └── files.go       # Gestion du FS + primitives de copie via RPC

    cmd/
    ├── make_dist/main.go  # Entrée du mode distribué
    └── worker/main.go     # Démarrage du worker RPC

## Commandes d’exécution

Lancer deux workers :

    go run cmd/worker/main.go 8001
    go run cmd/worker/main.go 8002

Lancer le master :

    go run cmd/make_dist/main.go tests/makefiles/file_transfer.mk \
        localhost:8001 localhost:8002

Exemple de sortie :

    [MASTER] Envoi → localhost:8001 :: A
    [MASTER] Envoi → localhost:8002 :: B
    [MASTER] Envoi → localhost:8001 :: C

================================================================================
# Notes G5K

Pour reproduire l’expérience :

    oarsub -I -l nodes=3,walltime=2:00:00

Installer Go :

    wget https://go.dev/dl/go1.22.5.linux-amd64.tar.gz
    tar -xzf go1.22.5.linux-amd64.tar.gz
    echo 'export PATH=$HOME/go/bin:$PATH' >> ~/.bashrc
    source ~/.bashrc

Cloner la branche :

    git clone -b parser git@gitlab.ensimag.fr:sadikic/projet_sys_dist_go_rpc.git

Ensuite :
- lancer workers sur nœuds 2 et 3
- lancer master sur nœud 1

================================================================================
# Séance 4 — Mesure des performances : Lanceur de processus et Make distribué

Cette section documente le travail réalisé dans le cadre de la séance 4 du projet.
L’objectif était de mesurer les performances brutes de notre implantation Go sur Grid5000,
puis d’évaluer l’évolution du temps d’exécution du make distribué en fonction du nombre
de workers, de la taille du graphe et du site de calcul.

---------------------------------------------------------------------------
## Mesure du coût de lancement d’un processus local en Go
---------------------------------------------------------------------------

Le but de cette première partie est d’estimer le coût minimal associé à la création d’un
processus sur une machine Grid5000, indépendamment du réseau. Cette mesure fournit la
constante d’amortissement de toute exécution dans le système distribué.

### Méthodologie

Un processus minimal POSIX ("true") a été exécuté plusieurs fois :

- 5 exécutions de préchauffage (warmup), ignorées.
- 20 mesures conservées, avec enregistrement dans un fichier CSV.
- Chaque mesure correspond à la durée exacte d'un appel exec.Command("true") exécuté
  localement.

Cette approche permet d'obtenir une estimation stable du coût minimal de création
d’un processus utilisateur.

### Script de benchmark

Un programme dédié a été ajouté dans cmd/bench_launcher/main.go.
Il génère un fichier launcher_results.csv contenant : run_id, duration_us.

Un script d'exécution automatique a également été ajouté (scripts/run_launcher_bench.sh)
pour compiler et exécuter le benchmark sur un nœud Grid5000.

### Résultats

Les mesures ont été exécutées sur le nœud gros-97 (site Nancy).
Les résultats sont enregistrés dans : results/launcher/launcher_gros97.csv.

---------------------------------------------------------------------------
## Mesure des performances du Make distribué
---------------------------------------------------------------------------

Cette partie vise à quantifier l’impact des éléments suivants :

- le site Grid5000 utilisé (Nancy, Rennes, Lyon),
- le nombre de workers (1, 2, 4 et 8),
- la taille du Makefile (small, medium, large),
- la latence réseau entre master et workers,
- la surcharge liée au lancement des workers et au transfert des commandes.

### Méthodologie

1. Un ensemble de nœuds est réservé pour chaque site.
2. Le master exécute un Makefile donné sur un nombre variable de workers.
3. Chaque combinaison est testée à l’aide du script scripts/run_make_experiments.sh.
4. Pour chaque paramètre :
   - 3 warmups (ignorés),
   - 5 mesures conservées dans un fichier CSV.

### Modifications apportées au code

Le fichier cmd/make_dist/main.go a été stabilisé et instrumenté pour supporter
les exécutions automatiques sur un ensemble configurable de workers.

Des makefiles synthétiques ont été ajoutés :

- tests/makefiles/small.mk
- tests/makefiles/medium.mk
- tests/makefiles/large.mk

### Script expérimental

Le script scripts/run_make_experiments.sh :

- prend en argument un nom d’instance et une liste de workers,
- sélectionne automatiquement 1, 2, 4 et 8 workers,
- exécute les Makefiles small, medium et large,
- produit un fichier results_<instance>.csv.

### Résultats collectés

Les mesures ont été réalisées sur trois sites distincts :

- Nancy → results/nancy/results_nancy.csv
- Rennes → results/rennes/results_rennes.csv
- Lyon → results/lyon/results_lyon.csv

---------------------------------------------------------------------------
## Visualisation des résultats
---------------------------------------------------------------------------

Un script Python plots/plot_make_results.py génère automatiquement :

- un graphe de performance par site,
- une comparaison multi-sites,
- un boxplot global,
- une heatmap workers × sites.

Les graphiques sont enregistrés dans plots/.

---------------------------------------------------------------------------
## Conclusion
---------------------------------------------------------------------------

Le travail réalisé permet de :

1. caractériser le coût intrinsèque de lancement d’un processus en Go ;
2. mesurer l’évolution du temps d’exécution du make distribué en fonction du site
   et du nombre de workers ;
3. fournir des données reproductibles et comparables ;
4. préparer la modélisation théorique demandée pour la séance suivante.
