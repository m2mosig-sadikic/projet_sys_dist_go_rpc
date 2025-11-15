package graph

import (
	"fmt"
	"sysd-make/internal/types"
)

// TopoSort renvoie un ordre d'exécution valide.
// On construit les degrés entrants correctement : dep -> target.
func TopoSort(g *types.Graph) ([]string, error) {

	// 1) Initialiser les degrés entrants à 0
	inDegree := make(map[string]int)
	for target := range g.Nodes {
		inDegree[target] = 0
	}

	// 2) Calculer les degrés entrants
	// Chaque dépendance dep → target augmente le inDegree[target]
	for target, node := range g.Nodes {
		for _, dep := range node.Deps {
			inDegree[target]++
			_ = dep
		}
	}

	// 3) File des nœuds sans dépendances (inDegree == 0)
	queue := []string{}
	for target, deg := range inDegree {
		if deg == 0 {
			queue = append(queue, target)
		}
	}

	order := []string{}

	// 4) Algorithme de Kahn
	for len(queue) > 0 {
		current := queue[0]
		queue = queue[1:]

		order = append(order, current)

		// Réduire le degré des cibles qui dépendent de current
		for target, node := range g.Nodes {
			for _, dep := range node.Deps {
				if dep.Target == current {
					inDegree[target]--
					if inDegree[target] == 0 {
						queue = append(queue, target)
					}
				}
			}
		}
	}

	// 5) Vérifier s'il reste des nœuds non traités => cycle
	if len(order) != len(g.Nodes) {
		return nil, fmt.Errorf("cycle détecté dans le graphe — dépendances circulaires")
	}

	return order, nil
}
