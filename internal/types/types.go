package types

// Rule représente une règle du Makefile.
// Exemple :
//   target: dep1 dep2
//       command
//
// Une règle contient :
// - une cible (Target)
// - une liste de dépendances (Deps)
// - la commande à exécuter (Cmd)
type Rule struct {
    Target string
    Deps   []string
    Cmd    string
}

// Node représente un nœud du graphe de dépendances.
// Un nœud correspond à une cible (Target).
type Node struct {
    Target string
    Deps   []*Node // pointeurs vers les dépendances
}

// Graph représente l’ensemble des règles sous forme de graphe orienté.
type Graph struct {
    Nodes map[string]*Node // Target → Node
}

// Makefile représente le Makefile entier après parsing.
type Makefile struct {
    Rules map[string]Rule // Target → Rule
}
