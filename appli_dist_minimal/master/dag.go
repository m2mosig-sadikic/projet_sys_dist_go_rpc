package main

import (
	"bufio"
	"fmt"
	"os"
	"strings"
)

// DAG représente le graphe acyclique de dépendances
type DAG struct {
	Tasks map[string]*Task
}

// ParseMakefile lit un Makefile simplifié et construit un DAG
func ParseMakefile(filename string) (*DAG, error) {
	file, err := os.Open(filename)
	if err != nil {
		return nil, err
	}
	defer file.Close()

	dag := &DAG{Tasks: make(map[string]*Task)}
	var currentTask *Task
	scanner := bufio.NewScanner(file)

	for scanner.Scan() {
		rawLine := scanner.Text()
		line := strings.TrimSpace(rawLine)

		// Ignorer lignes vides et commentaires
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}

		// Déclaration de cible (contient ":")
		if strings.Contains(line, ":") && !strings.HasPrefix(rawLine, "\t") {
			parts := strings.SplitN(line, ":", 2)
			name := strings.TrimSpace(parts[0])

			if name == "" {
				continue
			}

			// Parser les dépendances
			deps := []string{}
			if len(parts) > 1 {
				depStr := strings.TrimSpace(parts[1])
				if depStr != "" {
					deps = strings.Fields(depStr)
				}
			}

			currentTask = &Task{
				Name:         name,
				Dependencies: deps,
				Command:      "",
			}
			dag.Tasks[name] = currentTask
			continue
		}

		// Commande (commence par tabulation)
		if strings.HasPrefix(rawLine, "\t") && currentTask != nil {
			cmd := strings.TrimSpace(strings.TrimPrefix(rawLine, "\t"))

			// Substituer variables Make
			cmd = strings.ReplaceAll(cmd, "$@", currentTask.Name)
			if len(currentTask.Dependencies) > 0 {
				cmd = strings.ReplaceAll(cmd, "$<", currentTask.Dependencies[0])
				// $^ = toutes les dépendances
				cmd = strings.ReplaceAll(cmd, "$^", strings.Join(currentTask.Dependencies, " "))
			}

			currentTask.Command = cmd
		}
	}

	return dag, scanner.Err()
}

// GetReadyTasks retourne les tâches prêtes à s'exécuter
// Une tâche est prête si toutes ses dépendances (qui sont des tâches) sont complétées
func (d *DAG) GetReadyTasks(completed map[string]bool) []*Task {
	var ready []*Task

	for _, task := range d.Tasks {
		if completed[task.Name] {
			continue
		}

		allDepsDone := true
		for _, depName := range task.Dependencies {
			// Vérifier si c'est une tâche (et non un fichier)
			if _, isTask := d.Tasks[depName]; isTask {
				if !completed[depName] {
					allDepsDone = false
					break
				}
			}
		}

		if allDepsDone {
			ready = append(ready, task)
		}
	}

	return ready
}

// Validate vérifie qu'il n'y a pas de cycle
func (d *DAG) Validate() error {
	visited := make(map[string]bool)
	recStack := make(map[string]bool)

	var hasCycle func(string) bool
	hasCycle = func(taskName string) bool {
		visited[taskName] = true
		recStack[taskName] = true

		if task, ok := d.Tasks[taskName]; ok {
			for _, depName := range task.Dependencies {
				if _, isTask := d.Tasks[depName]; !isTask {
					continue
				}
				if !visited[depName] {
					if hasCycle(depName) {
						return true
					}
				} else if recStack[depName] {
					return true
				}
			}
		}

		recStack[taskName] = false
		return false
	}

	for taskName := range d.Tasks {
		if !visited[taskName] && hasCycle(taskName) {
			return fmt.Errorf("cycle détecté dans le DAG")
		}
	}

	return nil
}
