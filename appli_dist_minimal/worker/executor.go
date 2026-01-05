package main

import (
	"context"
	"fmt"
	"log"
	"os/exec"
	"strings"
	"time"
)

// TaskTimeout est le timeout par défaut pour une tâche
const TaskTimeout = 60 * time.Second

// ExecuteTask exécute une commande shell avec timeout
func ExecuteTask(taskName, command string) error {
	log.Printf("[EXECUTOR] Démarrage: %s\n", taskName)
	log.Printf("[EXECUTOR] Commande: %s\n", command)

	// Créer un contexte avec timeout
	ctx, cancel := context.WithTimeout(context.Background(), TaskTimeout)
	defer cancel()

	// Créer la commande avec contexte
	cmd := exec.CommandContext(ctx, "bash", "-c", command)

	// Exécuter
	output, err := cmd.CombinedOutput()

	// Vérifier si c'est un timeout
	if ctx.Err() == context.DeadlineExceeded {
		log.Printf("[EXECUTOR] Timeout: %s (après %v)\n", taskName, TaskTimeout)
		return fmt.Errorf("timeout après %v", TaskTimeout)
	}

	if err != nil {
		log.Printf("[EXECUTOR] Échec: %s\n", taskName)
		log.Printf("[EXECUTOR] Erreur: %v\n", err)
		if len(output) > 0 {
			log.Printf("[EXECUTOR] Output: %s\n", strings.TrimSpace(string(output)))
		}
		return fmt.Errorf("commande échouée: %v", err)
	}

	log.Printf("[EXECUTOR] Succès: %s\n", taskName)
	return nil
}
