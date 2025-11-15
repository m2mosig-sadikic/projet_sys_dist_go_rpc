package executor

import (
    "fmt"
    "os"
    "os/exec"
    "strings"
)

// RunCommand exécute une commande shell (par ex: "echo hello")
func RunCommand(cmd string) error {
    if strings.TrimSpace(cmd) == "" {
        return nil
    }

    fmt.Println("Exécution:", cmd)

    // On utilise "sh -c" pour supporter les commandes simples
    command := exec.Command("sh", "-c", cmd)

    // On relie stdout/stderr au terminal de l’utilisateur
    command.Stdout = os.Stdout
    command.Stderr = os.Stderr

    err := command.Run()
    if err != nil {
        return fmt.Errorf("échec exécution '%s': %w", cmd, err)
    }

    return nil
}

