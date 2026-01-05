package main

import (
	"flag"
	"fmt"
	"log"
	"net/rpc"
	"os"
	"os/signal"
	"syscall"
	"time"
)

// TaskRequest est la requête RPC pour demander une tâche
type TaskRequest struct {
	TaskName     string
	Command      string
	Dependencies []string
	Status       string
}

// TaskResult est le résultat RPC d'une tâche
type TaskResult struct {
	WorkerID      string
	TaskName      string
	Success       bool
	ExecutionTime time.Duration
	ErrorMessage  string
}

// Worker représente un worker
type Worker struct {
	ID         string
	MasterAddr string
	done       chan bool
	sigChan    chan os.Signal
}

// NewWorker crée un nouveau worker
func NewWorker(id, masterAddr string) *Worker {
	return &Worker{
		ID:         id,
		MasterAddr: masterAddr,
		done:       make(chan bool),
		sigChan:    make(chan os.Signal, 1),
	}
}

// Start démarre le worker
func (w *Worker) Start() error {
	log.Printf("=== Worker %s ===\n", w.ID)
	log.Printf("Master: %s\n", w.MasterAddr)

	// Gérer les signaux
	signal.Notify(w.sigChan, syscall.SIGINT, syscall.SIGTERM)
	go func() {
		<-w.sigChan
		log.Printf("[%s] Signal reçu, arrêt...\n", w.ID)
		close(w.done)
		os.Exit(0)
	}()

	// Boucle principale
	ticker := time.NewTicker(500 * time.Millisecond) // Polling plus rapide
	defer ticker.Stop()

	reconnectDelay := 1 * time.Second
	maxReconnect := 10
	reconnectCount := 0

	for {
		select {
		case <-w.done:
			return nil

		case <-ticker.C:
			// Se connecter au master
			client, err := rpc.Dial("tcp", w.MasterAddr)
			if err != nil {
				reconnectCount++
				if reconnectCount <= maxReconnect {
					log.Printf("[%s] Connexion impossible (%d/%d): %v\n",
						w.ID, reconnectCount, maxReconnect, err)
					time.Sleep(reconnectDelay)
					reconnectDelay = time.Duration(float64(reconnectDelay) * 1.5)
					continue
				}
				log.Printf("[%s] Nombre max de reconnexions atteint\n", w.ID)
				return fmt.Errorf("impossible de se connecter au master")
			}

			// Reset compteur de reconnexion
			reconnectCount = 0
			reconnectDelay = 1 * time.Second

			// Demander une tâche
			var reply TaskRequest
			err = client.Call("Master.RequestTask", w.ID, &reply)
			client.Close()

			if err != nil {
				log.Printf("[%s] Erreur RPC: %v\n", w.ID, err)
				continue
			}

			// Traiter la réponse
			switch reply.Status {
			case "FINISHED":
				log.Printf("[%s] Exécution terminée - arrêt du worker\n", w.ID)
				return nil

			case "WAITING":
				time.Sleep(500 * time.Millisecond)
				continue

			case "OK":
				// Exécuter la tâche
				log.Printf("[%s] Exécution: %s\n", w.ID, reply.TaskName)
				start := time.Now()
				err := ExecuteTask(reply.TaskName, reply.Command)
				duration := time.Since(start)

				// Rapporter le résultat
				result := TaskResult{
					WorkerID:      w.ID,
					TaskName:      reply.TaskName,
					Success:       err == nil,
					ExecutionTime: duration,
				}
				if err != nil {
					result.ErrorMessage = err.Error()
				}

				// Envoyer le résultat
				reportClient, err := rpc.Dial("tcp", w.MasterAddr)
				if err != nil {
					log.Printf("[%s] Erreur connexion pour rapport: %v\n", w.ID, err)
					continue
				}

				var reportReply bool
				reportClient.Call("Master.ReportTaskResult", result, &reportReply)
				reportClient.Close()

				log.Printf("[%s] Tâche complétée: %s (%.3fs)\n",
					w.ID, reply.TaskName, duration.Seconds())
			}
		}
	}
}

func main() {
	id := flag.String("id", "worker_default", "ID du worker")
	master := flag.String("master", "localhost:9001", "Adresse du master")
	flag.Parse()

	worker := NewWorker(*id, *master)

	if err := worker.Start(); err != nil {
		log.Fatalf("Erreur: %v\n", err)
	}

	log.Printf("[%s] Arrêté\n", *id)
}
