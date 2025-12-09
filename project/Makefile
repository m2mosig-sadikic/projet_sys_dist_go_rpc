# Makefile pour le lanceur distribué
# Usage: make build, make deploy, make test

.PHONY: build clean deploy test-local help

# Variables
WORKER_BIN = worker
MASTER_BIN = master
LAUNCHER_BIN = launcher

# Compilation
build:
	@echo "🔨 Compilation des binaires..."
	go build -o $(WORKER_BIN) ./cmd/worker
	go build -o $(MASTER_BIN) ./cmd/master
	go build -o $(LAUNCHER_BIN) ./cmd/launcher
	@echo "✅ Compilation terminée : $(WORKER_BIN), $(MASTER_BIN), $(LAUNCHER_BIN)"

# Test local (sans Grid5000)
test-local: build
	@echo "🧪 Test local en cours..."
	@echo "   Démarrage du worker..."
	./$(WORKER_BIN) --port 1234 --log worker.log &
	@sleep 2
	@echo "   Test de commandes..."
	./$(MASTER_BIN) --host localhost:1234 --cmd "uname -a"
	./$(MASTER_BIN) --host localhost:1234 --cmd "echo 'Test réussi!'"
	./$(MASTER_BIN) --host localhost:1234 --cmd "ls -la"
	@pkill -f $(WORKER_BIN)
	@echo "✅ Tests locaux terminés"

# Nettoyage
clean:
	@echo "🧹 Nettoyage..."
	rm -f $(WORKER_BIN) $(MASTER_BIN) $(LAUNCHER_BIN)
	rm -f *.log
	rm -rf results/*
	@echo "✅ Nettoyage terminé"

# Aide
help:
	@echo "Commandes disponibles:"
	@echo "  make build       - Compile les binaires"
	@echo "  make test-local  - Test en local (2 terminaux simulés)"
	@echo "  make clean       - Nettoie les binaires et logs"
	@echo ""
	@echo "Pour Grid5000:"
	@echo "  ./scripts/deploy_g5k.sh     - Déploie sur G5K"
	@echo "  ./scripts/bench_latency.sh  - Lance les benchmarks"
	@echo "  python3 scripts/plot_results.py results/  - Génère les graphiques"