package main

import "time"

// Task représente une tâche du Makefile
type Task struct {
	Name         string
	Dependencies []string
	Command      string
}

// TaskRequest est la requête RPC pour demander une tâche
type TaskRequest struct {
	TaskName     string
	Command      string
	Dependencies []string
	Status       string // "OK", "WAITING", "FINISHED"
}

// TaskResult est le résultat RPC d'une tâche exécutée
type TaskResult struct {
	WorkerID      string
	TaskName      string
	Success       bool
	ExecutionTime time.Duration
	ErrorMessage  string
}

// ExperimentMetrics contient toutes les métriques d'une exécution
type ExperimentMetrics struct {
	// Identification
	Site        string
	MasterNode  string
	NumWorkers  int
	WorkerNodes []string
	Round       int

	// Timestamps
	StartTime     time.Time
	FirstTaskTime time.Time
	LastTaskTime  time.Time
	EndTime       time.Time

	// Durées
	LaunchTime    time.Duration // Temps de lancement des workers
	ParsingTime   time.Duration // Temps de parsing du Makefile
	SplittingTime time.Duration // Temps de construction du DAG
	ExecutionTime time.Duration // Temps d'exécution des tâches
	TotalTime     time.Duration // Temps total

	// Compteurs
	TasksTotal     int
	TasksCompleted int
	TasksFailed    int
}
