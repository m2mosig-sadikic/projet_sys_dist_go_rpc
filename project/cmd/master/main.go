// package master
package main

import (
	"flag"
	"fmt"
	"log"
	"net/rpc"
	"project/pkg/launcher"
	"time"
)

func main() {
	host := flag.String("host", "localhost:1234", "Adresse du worker (host:port)")
	cmd := flag.String("cmd", "", "Commande à exécuter à distance")
	flag.Parse()

	if *cmd == "" {
		fmt.Println("Usage: master --host worker1:1234 --cmd \"ls -la\"")
		return
	}

	// Connexion au worker distant
	log.Printf("🔗 Connexion à %s...", *host)
	client, err := rpc.Dial("tcp", *host)
	if err != nil {
		log.Fatalf("❌ Erreur connexion: %v", err)
	}
	defer client.Close()

	// Appel RPC
	var result launcher.CommandResult
	start := time.Now()

	log.Printf("📤 Envoi commande: %s", *cmd)
	err = client.Call("WorkerService.ExecuteCommand", *cmd, &result)
	if err != nil {
		log.Fatalf("❌ Erreur RPC: %v", err)
	}

	rpcLatency := time.Since(start)

	// Affichage des résultats
	fmt.Println("\n=== RÉSULTAT D'EXÉCUTION ===")
	fmt.Printf("Commande    : %s\n", result.Command)
	fmt.Printf("Exit Code   : %d\n", result.ExitCode)
	fmt.Printf("Durée exec  : %v\n", result.Duration)
	fmt.Printf("Latence RPC : %v\n", rpcLatency)
	fmt.Println("\n--- STDOUT ---")
	fmt.Println(result.Stdout)
	if result.Stderr != "" {
		fmt.Println("\n--- STDERR ---")
		fmt.Println(result.Stderr)
	}
}