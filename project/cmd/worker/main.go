// package worker
package main

import (
	"flag"
	"fmt"
	"log"
	"net"
	"net/rpc"
	"project/pkg/launcher"
)

// WorkerService expose les méthodes RPC
type WorkerService struct {
	launcher *launcher.Launcher
	logger   launcher.Logger
}

// ExecuteCommand est la méthode RPC appelée à distance
func (w *WorkerService) ExecuteCommand(cmd string, result *launcher.CommandResult) error {
	log.Printf("📥 Commande reçue: %s", cmd)
	
	*result = w.launcher.Run(cmd)
	
	log.Printf("✅ Exécution terminée (exit=%d, durée=%v)", result.ExitCode, result.Duration)
	return nil
}

func main() {
	port := flag.Int("port", 1234, "Port d'écoute RPC")
	logPath := flag.String("log", "worker.log", "Fichier de log")
	flag.Parse()

	// Initialisation du logger
	logger, err := launcher.NewLogger(*logPath)
	if err != nil {
		log.Fatalf("❌ Erreur logger: %v", err)
	}
	defer logger.Close()

	// Initialisation du launcher
	l := launcher.NewLauncher(logger)

	// Création du service RPC
	service := &WorkerService{
		launcher: l,
		logger:   logger,
	}

	// Enregistrement RPC
	err = rpc.Register(service)
	if err != nil {
		log.Fatalf("❌ Erreur enregistrement RPC: %v", err)
	}

	// Démarrage du serveur TCP
	listener, err := net.Listen("tcp", fmt.Sprintf(":%d", *port))
	if err != nil {
		log.Fatalf("❌ Erreur écoute port %d: %v", *port, err)
	}
	defer listener.Close()

	log.Printf("🚀 Worker RPC démarré sur port %d", *port)
	log.Printf("📂 Logs dans: %s", *logPath)

	// Acceptation des connexions
	for {
		conn, err := listener.Accept()
		if err != nil {
			log.Printf("⚠️ Erreur connexion: %v", err)
			continue
		}
		go rpc.ServeConn(conn)
	}
}