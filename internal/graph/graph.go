package graph

import (
	"fmt"

	"sysd-make/internal/types"
)

// BuildGraph construit un graphe orienté (DAG) à partir d'un Makefile parsé.
//
// Le graphe contient un Node par cible, avec des pointeurs vers les dépendances.
// Exemple :
//    A: B C
// devient A → B, A → C
func BuildGraph(mf *types.Makefile) (*types.Graph, error) {

	g := &types.Graph{
		Nodes: make(map[string]*types.Node),
	}

	// --- 1) Créer un Node pour chaque cible ---
	for target := range mf.Rules {
		g.Nodes[target] = &types.Node{
			Target: target,
			Deps:   []*types.Node{},
		}
	}

	// --- 2) Lier chaque Node avec ses dépendances ---
	for target, rule := range mf.Rules {

		node := g.Nodes[target]

		for _, dep := range rule.Deps {

			// Si la dépendance n'a pas de règle → erreur
			depNode, exists := g.Nodes[dep]
			if !exists {
				return nil, fmt.Errorf(
					"dépendance '%s' utilisée dans '%s' mais aucune règle ne la définit",
					dep, target,
				)
			}

			node.Deps = append(node.Deps, depNode)
		}
	}

	return g, nil
}

func PrintGraphASCII(g *types.Graph) {
	fmt.Println("Représentation ASCII du graphe :")
	for target, node := range g.Nodes {
		fmt.Println(target)

		if len(node.Deps) == 0 {
			fmt.Println(" └─ (aucune dépendance)")
			fmt.Println()
			continue
		}

		for i, dep := range node.Deps {
			isLast := i == len(node.Deps)-1
			if isLast {
				fmt.Printf(" └─ %s\n", dep.Target)
			} else {
				fmt.Printf(" ├─ %s\n", dep.Target)
			}
		}
		fmt.Println()
	}
}

