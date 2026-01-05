package main

import (
	"flag"
	"fmt"
	"log"
	"net"
	"net/rpc"
	"os"
	"os/signal"
	"strings"
	"sync"
	"syscall"
	"time"
)

// Master orchestre l'exécution distribuée
type Master struct {
	port          int
	makefilePath  string
	dag           *DAG
	scheduler     *Scheduler
	metrics       *MetricsCollector
	done          chan bool
	sigChan       chan os.Signal
	numWorkers    int
	firstTaskDone bool
	csvOutput     string
	mu            sync.Mutex // Protection pour firstTaskDone
}

// NewMaster crée une nouvelle instance du master
func NewMaster(port int, makefilePath string, numWorkers int, site, masterNode string, workerNodes []string, round int, csvOutput string) (*Master, error) {
	log.Printf("=== Master - Makefile Distribué ===\n")
	log.Printf("Site: %s, Workers: %d, Round: %d\n", site, numWorkers, round)

	// Parser le Makefile
	startParse := time.Now()
	dag, err := ParseMakefile(makefilePath)
	if err != nil {
		return nil, fmt.Errorf("erreur parsing: %v", err)
	}
	parseDuration := time.Since(startParse)

	// Valider le DAG
	startSplit := time.Now()
	if err := dag.Validate(); err != nil {
		return nil, fmt.Errorf("erreur validation DAG: %v", err)
	}
	splitDuration := time.Since(startSplit)

	log.Printf("Makefile parsé: %d tâches\n", len(dag.Tasks))

	// Créer le scheduler
	scheduler := NewScheduler(dag)

	// Créer le collecteur de métriques
	metricsCollector := NewMetricsCollector(site, masterNode, numWorkers, workerNodes, round)
	metricsCollector.RecordParsing(parseDuration)
	metricsCollector.RecordSplitting(splitDuration)

	master := &Master{
		port:          port,
		makefilePath:  makefilePath,
		dag:           dag,
		scheduler:     scheduler,
		metrics:       metricsCollector,
		done:          make(chan bool),
		sigChan:       make(chan os.Signal, 1),
		numWorkers:    numWorkers,
		firstTaskDone: false,
		csvOutput:     csvOutput,
	}

	return master, nil
}

// RequestTask - RPC appelée par les workers pour demander une tâche
func (m *Master) RequestTask(workerID string, reply *TaskRequest) error {
	task, status := m.scheduler.RequestTask(workerID)

	reply.Status = status

	if status == "OK" && task != nil {
		reply.TaskName = task.Name
		reply.Command = task.Command
		reply.Dependencies = task.Dependencies
		log.Printf("[%s] Tâche assignée: %s\n", workerID, task.Name)

		// Enregistrer la première tâche (thread-safe)
		m.mu.Lock()
		if !m.firstTaskDone {
			m.metrics.RecordFirstTask()
			m.firstTaskDone = true
		}
		m.mu.Unlock()
	} else if status == "FINISHED" {
		log.Printf("[%s] Exécution terminée\n", workerID)
	}

	return nil
}

// ReportTaskResult - RPC appelée par les workers pour rapporter un résultat
func (m *Master) ReportTaskResult(result TaskResult, reply *bool) error {
	log.Printf("[%s] Rapport: %s (success=%v, time=%.3fs)\n",
		result.WorkerID, result.TaskName, result.Success, result.ExecutionTime.Seconds())

	if result.Success {
		m.scheduler.CompleteTask(result.TaskName)

		// Vérifier si c'est la fin
		if m.scheduler.IsComplete() {
			m.metrics.RecordLastTask()
			log.Println("========== EXÉCUTION TERMINÉE ==========")

			completed, total := m.scheduler.GetProgress()
			m.metrics.Finalize(total, completed, 0)

			// Exporter CSV AVANT de signaler la fin
			if m.csvOutput != "" {
				metrics := m.metrics.GetMetricsCopy()
				if err := ExportToCSV(m.csvOutput, metrics); err != nil {
					log.Printf("ATTENTION: Erreur export CSV: %v\n", err)
				} else {
					log.Printf("Métriques exportées dans %s\n", m.csvOutput)
				}
			}

			// Attendre un peu pour que les workers reçoivent le signal FINISHED
			go func() {
				time.Sleep(2 * time.Second)
				close(m.done)
			}()
		}
	} else {
		m.scheduler.FailTask(result.TaskName)
		log.Printf("ERREUR: Tâche %s échouée: %s\n", result.TaskName, result.ErrorMessage)
	}

	*reply = true
	return nil
}

// Start démarre le master
func (m *Master) Start() error {
	// Gérer les signaux
	signal.Notify(m.sigChan, syscall.SIGINT, syscall.SIGTERM)
	go func() {
		<-m.sigChan
		log.Println("Signal reçu, arrêt...")
		close(m.done)
		os.Exit(1)
	}()

	// Enregistrer les RPC
	rpc.Register(m)

	// Écouter sur toutes les interfaces
	listener, err := net.Listen("tcp", fmt.Sprintf("0.0.0.0:%d", m.port))
	if err != nil {
		return fmt.Errorf("erreur Listen: %v", err)
	}

	log.Printf("Master écoute sur 0.0.0.0:%d\n", m.port)

	// Accepter les connexions
	go func() {
		for {
			conn, err := listener.Accept()
			if err != nil {
				select {
				case <-m.done:
					listener.Close()
					return
				default:
					log.Printf("Accept error: %v\n", err)
					continue
				}
			}
			go rpc.ServeConn(conn)
		}
	}()

	// Attendre la fin
	<-m.done

	return nil
}

// GetMetrics retourne les métriques (thread-safe)
func (m *Master) GetMetrics() ExperimentMetrics {
	return m.metrics.GetMetricsCopy()
}

func main() {
	// Arguments
	port := flag.Int("port", 9001, "Port RPC du master")
	makefile := flag.String("makefile", "Makefile.sample", "Chemin du Makefile")
	numWorkers := flag.Int("num-workers", 2, "Nombre de workers")
	site := flag.String("site", "local", "Site Grid5000")
	masterNode := flag.String("master-node", "localhost", "Nœud master")
	workerNodesStr := flag.String("worker-nodes", "", "Nœuds workers séparés par ','")
	round := flag.Int("round", 1, "Numéro du round")
	csvOutput := flag.String("csv", "", "Fichier CSV de sortie")
	flag.Parse()

	// Parser les worker nodes
	var workerNodes []string
	if *workerNodesStr != "" {
		workerNodes = strings.Split(*workerNodesStr, ",")
	}

	// Créer le master (passer csvOutput au constructeur)
	master, err := NewMaster(*port, *makefile, *numWorkers, *site, *masterNode, workerNodes, *round, *csvOutput)
	if err != nil {
		log.Fatalf("Erreur initialisation: %v\n", err)
	}

	// Démarrer
	if err := master.Start(); err != nil {
		log.Fatalf("Erreur exécution: %v\n", err)
	}

	log.Println("Master arrêté")
}
