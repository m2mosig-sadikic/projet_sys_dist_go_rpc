package distributed

import "errors"

// Request envoyé par le master au worker
type ExecRequest struct {
    Target string // nom de la tâche
    Cmd    string // commande shell à exécuter
}

// Réponse envoyée par le worker
type ExecResponse struct {
    Success bool
    Output  string
    Error   string
}

// Interface RPC exposée par le worker
type WorkerRPC interface {
    Execute(req ExecRequest, res *ExecResponse) error
}

var ErrEmptyCommand = errors.New("commande vide")
