# Phase 1 --- Make Séquentiel

Ce module implémente la première partie du projet : une version
**séquentielle** simplifiée de GNU Make**.**\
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

Définit toutes les structures utilisées : - `Rule` : règle du Makefile\
- `Node` : nœud du DAG\
- `Graph` : graphe des règles\
- `Makefile` : ensemble des règles parsées

------------------------------------------------------------------------

### `internal/parser/parser.go`

Responsable du parsing : - lit un Makefile simplifié\
- extrait cibles, dépendances et commandes\
- gère la syntaxe et les erreurs\
- renvoie un objet `Makefile` structuré

------------------------------------------------------------------------

### `internal/graph/graph.go`

Construit le **DAG** : - crée un nœud par cible\
- relie les dépendances\
- détecte les dépendances sans règle associée\
- renvoie une structure `Graph` complète

------------------------------------------------------------------------

### `internal/graph/scheduler.go`

Implémente le **tri topologique** (algorithme de Kahn) : - calcule les
degrés entrants\
- identifie les nœuds disponibles\
- génère un ordre d'exécution valide\
- détecte les cycles

------------------------------------------------------------------------

### `internal/executor/executor.go` (optionnel)

Permet d'exécuter les commandes via `sh -c` : - affichage stdout/stderr\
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

