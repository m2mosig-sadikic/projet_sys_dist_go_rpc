package main

import (
	"sync"
	"time"
)

// Scheduler gère l'attribution des tâches sans doublons
type Scheduler struct {
	dag            *DAG
	completedTasks map[string]bool
	assignedTasks  map[string]bool // CRUCIAL : évite les doublons
	taskStartTimes map[string]time.Time
	mu             sync.Mutex
}

// NewScheduler crée un nouveau scheduler
func NewScheduler(dag *DAG) *Scheduler {
	return &Scheduler{
		dag:            dag,
		completedTasks: make(map[string]bool),
		assignedTasks:  make(map[string]bool),
		taskStartTimes: make(map[string]time.Time),
	}
}

// RequestTask retourne une tâche disponible pour un worker
// Retourne nil si aucune tâche n'est disponible
func (s *Scheduler) RequestTask(workerID string) (*Task, string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	// Vérifier si toutes les tâches sont complétées
	if len(s.completedTasks) == len(s.dag.Tasks) {
		return nil, "FINISHED"
	}

	// Chercher une tâche prête ET non assignée
	readyTasks := s.dag.GetReadyTasks(s.completedTasks)

	for _, task := range readyTasks {
		// Vérifier que la tâche n'est ni complétée ni déjà assignée
		if !s.completedTasks[task.Name] && !s.assignedTasks[task.Name] {
			// Assigner la tâche
			s.assignedTasks[task.Name] = true
			s.taskStartTimes[task.Name] = time.Now()
			return task, "OK"
		}
	}

	// Aucune tâche disponible (mais pas fini)
	return nil, "WAITING"
}

// CompleteTask marque une tâche comme complétée
func (s *Scheduler) CompleteTask(taskName string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	s.completedTasks[taskName] = true
	delete(s.assignedTasks, taskName) // Retirer des assignées
}

// FailTask libère une tâche échouée pour réassignation
func (s *Scheduler) FailTask(taskName string) {
	s.mu.Lock()
	defer s.mu.Unlock()

	delete(s.assignedTasks, taskName) // Permettre réassignation
}

// GetProgress retourne le nombre de tâches complétées
func (s *Scheduler) GetProgress() (completed, total int) {
	s.mu.Lock()
	defer s.mu.Unlock()

	return len(s.completedTasks), len(s.dag.Tasks)
}

// IsComplete vérifie si toutes les tâches sont complétées
func (s *Scheduler) IsComplete() bool {
	s.mu.Lock()
	defer s.mu.Unlock()

	return len(s.completedTasks) == len(s.dag.Tasks)
}
