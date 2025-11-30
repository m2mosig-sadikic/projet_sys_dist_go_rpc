package distributed

// =============== EXECUTION RPC ===================

type ExecRequest struct {
    Target string
    Cmd    string
}

type ExecResponse struct {
    Success bool
    Output  string
    Error   string

    // Liste des fichiers produits (nouvelle exigence séance 3)
    ProducedFiles []string
}

// =============== FILE TRANSFER RPC ===================

// Requête pour récupérer un fichier
type GetFileRequest struct {
    Filename string
}

// Réponse contenant les données du fichier
type GetFileResponse struct {
    Data []byte
    Err  string
}

// Requête pour déposer un fichier
type PutFileRequest struct {
    Filename string
    Data     []byte
}

// Réponse PutFile
type PutFileResponse struct {
    Success bool
    Err     string
}

