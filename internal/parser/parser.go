package parser

import (
	"bufio"
	"fmt"
	"os"
	"strings"

	"sysd-make/internal/types"
)

// ParseMakefile lit un Makefile simplifié et renvoie une structure Makefile.
// Format attendu :
//   target: dep1 dep2
//       command
//
// Pas de variables, pas de multiples commandes, pas de recettes complexes.
func ParseMakefile(path string) (*types.Makefile, error) {
	file, err := os.Open(path)
	if err != nil {
		return nil, fmt.Errorf("erreur ouverture makefile: %w", err)
	}
	defer file.Close()

	makefile := &types.Makefile{
		Rules: make(map[string]types.Rule),
	}

	scanner := bufio.NewScanner(file)

	var currentTarget string

	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())

		// Ignorer lignes vides ou commentaires
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}

		// Cas 1 : ligne cible
		// Format : target: dep1 dep2 dep3
		if strings.Contains(line, ":") && !strings.HasPrefix(line, "\t") {
			parts := strings.SplitN(line, ":", 2)
			target := strings.TrimSpace(parts[0])
			depsLine := strings.TrimSpace(parts[1])

			var deps []string
			if depsLine != "" {
				deps = strings.Fields(depsLine) // sépare par espace
			}

			// On stocke la règle sans commande pour l'instant
			makefile.Rules[target] = types.Rule{
				Target: target,
				Deps:   deps,
				Cmd:    "",
			}

			currentTarget = target
			continue
		}

		// Cas 2 : ligne de commande
		// Elle commence obligatoirement par une tabulation
		if strings.HasPrefix(scanner.Text(), "\t") {
			if currentTarget == "" {
				return nil, fmt.Errorf("commande trouvée sans cible préalable : %s", line)
			}

			cmd := strings.TrimSpace(line)

			rule := makefile.Rules[currentTarget]
			rule.Cmd = cmd
			makefile.Rules[currentTarget] = rule
			continue
		}

		// Si la ligne ne correspond à rien
		return nil, fmt.Errorf("ligne invalide : %s", line)
	}

	if err := scanner.Err(); err != nil {
		return nil, fmt.Errorf("erreur lecture fichier: %w", err)
	}

	return makefile, nil
}
