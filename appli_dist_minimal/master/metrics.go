package main

import (
	"encoding/csv"
	"fmt"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

// MetricsCollector collecte les métriques d'exécution
type MetricsCollector struct {
	Metrics ExperimentMetrics
	mu      sync.Mutex // Protection contre les accès concurrents
}

// NewMetricsCollector crée un nouveau collecteur de métriques
func NewMetricsCollector(site, masterNode string, numWorkers int, workerNodes []string, round int) *MetricsCollector {
	return &MetricsCollector{
		Metrics: ExperimentMetrics{
			Site:        site,
			MasterNode:  masterNode,
			NumWorkers:  numWorkers,
			WorkerNodes: workerNodes,
			Round:       round,
			StartTime:   time.Now(),
		},
	}
}

// RecordParsing enregistre le temps de parsing
func (m *MetricsCollector) RecordParsing(duration time.Duration) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.Metrics.ParsingTime = duration
}

// RecordSplitting enregistre le temps de splitting
func (m *MetricsCollector) RecordSplitting(duration time.Duration) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.Metrics.SplittingTime = duration
}

// RecordFirstTask enregistre le début de la première tâche
func (m *MetricsCollector) RecordFirstTask() {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.Metrics.FirstTaskTime.IsZero() {
		m.Metrics.FirstTaskTime = time.Now()
		m.Metrics.LaunchTime = m.Metrics.FirstTaskTime.Sub(m.Metrics.StartTime)
	}
}

// RecordLastTask enregistre la fin de la dernière tâche
func (m *MetricsCollector) RecordLastTask() {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.Metrics.LastTaskTime = time.Now()
	if !m.Metrics.FirstTaskTime.IsZero() {
		m.Metrics.ExecutionTime = m.Metrics.LastTaskTime.Sub(m.Metrics.FirstTaskTime)
	}
}

// Finalize finalise les métriques
func (m *MetricsCollector) Finalize(tasksTotal, tasksCompleted, tasksFailed int) {
	m.mu.Lock()
	defer m.mu.Unlock()
	m.Metrics.EndTime = time.Now()
	m.Metrics.TotalTime = m.Metrics.EndTime.Sub(m.Metrics.StartTime)
	m.Metrics.TasksTotal = tasksTotal
	m.Metrics.TasksCompleted = tasksCompleted
	m.Metrics.TasksFailed = tasksFailed
}

// GetMetricsCopy retourne une copie thread-safe des métriques
func (m *MetricsCollector) GetMetricsCopy() ExperimentMetrics {
	m.mu.Lock()
	defer m.mu.Unlock()
	return m.Metrics
}

// ExportToCSV exporte les métriques dans un fichier CSV
// Le fichier est nommé {site}.csv et contient toutes les exécutions
func ExportToCSV(filename string, metrics ExperimentMetrics) error {
	// Vérifier si le fichier existe
	fileExists := false
	if _, err := os.Stat(filename); err == nil {
		fileExists = true
	}

	// Ouvrir le fichier en mode append
	file, err := os.OpenFile(filename, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0644)
	if err != nil {
		return fmt.Errorf("erreur ouverture CSV: %v", err)
	}
	defer file.Close()

	writer := csv.NewWriter(file)
	defer writer.Flush()

	// Écrire l'en-tête si le fichier est nouveau
	if !fileExists {
		header := []string{
			"site",
			"master_node",
			"num_workers",
			"worker_nodes",
			"round",
			"t_launch_s",
			"t_parsing_s",
			"t_splitting_s",
			"t_execution_s",
			"t_total_s",
			"tasks_total",
			"tasks_completed",
			"tasks_failed",
		}
		if err := writer.Write(header); err != nil {
			return fmt.Errorf("erreur écriture en-tête: %v", err)
		}
	}

	// Écrire les données
	record := []string{
		metrics.Site,
		metrics.MasterNode,
		strconv.Itoa(metrics.NumWorkers),
		strings.Join(metrics.WorkerNodes, ";"),
		strconv.Itoa(metrics.Round),
		fmt.Sprintf("%.3f", metrics.LaunchTime.Seconds()),
		fmt.Sprintf("%.3f", metrics.ParsingTime.Seconds()),
		fmt.Sprintf("%.3f", metrics.SplittingTime.Seconds()),
		fmt.Sprintf("%.3f", metrics.ExecutionTime.Seconds()),
		fmt.Sprintf("%.3f", metrics.TotalTime.Seconds()),
		strconv.Itoa(metrics.TasksTotal),
		strconv.Itoa(metrics.TasksCompleted),
		strconv.Itoa(metrics.TasksFailed),
	}

	if err := writer.Write(record); err != nil {
		return fmt.Errorf("erreur écriture données: %v", err)
	}

	return nil
}
