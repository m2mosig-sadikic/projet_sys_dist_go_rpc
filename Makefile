# Makefile simplifié - Ping-Pong RPC sur Grid5000

.PHONY: help run-interactive check-nodes process-results clean

# Variables
SITE ?= nantes
WALLTIME ?= 02:00:00

# Couleurs
BLUE = \033[0;34m
GREEN = \033[0;32m
YELLOW = \033[1;33m
NC = \033[0m

##@ Commandes principales

help: ## Afficher cette aide
	@echo "========================================="
	@echo "  Ping-Pong RPC - Grid5000"
	@echo "========================================="
	@echo ""
	@echo "Utilisation:"
	@echo "  make run-interactive    Réserver des nœuds et lancer le shell"
	@echo "  make check-nodes        Vérifier les nœuds réservés"
	@echo "  make process-results    Traiter les résultats"
	@echo "  make clean              Nettoyer les fichiers temporaires"

run-interactive: ## Réserver 2 nœuds et lancer un shell interactif
	@echo "$(BLUE)=== Réservation de 2 nœuds sur $(SITE) ===$(NC)"
	@echo "Une fois dans le shell, lancez: ./master_run.sh"
	@echo ""
	@oarsub -I -l nodes=2,walltime=$(WALLTIME)

check-nodes: ## Vérifier les nœuds réservés
	@if [ -n "$$OAR_JOB_ID" ]; then \
		echo "$(GREEN)✓ Job OAR actif (ID: $$OAR_JOB_ID)$(NC)"; \
		echo "Nœuds réservés:"; \
		cat $$OAR_FILE_NODES; \
		echo "Total: $$(cat $$OAR_FILE_NODES | wc -l) nœuds"; \
	else \
		echo "$(YELLOW)✗ Pas dans un job OAR$(NC)"; \
		echo "Lancez: make run-interactive"; \
	fi

process-results: ## Traiter les résultats de la dernière expérimentation
	@latest=$$(ls -td experiments/pingpong_* 2>/dev/null | head -1); \
	if [ -n "$$latest" ]; then \
		echo "$(BLUE)Traitement de: $$latest$(NC)"; \
		./process_results.sh "$$latest"; \
	else \
		echo "$(YELLOW)Aucune expérimentation trouvée$(NC)"; \
	fi

clean: ## Nettoyer les fichiers temporaires
	@echo "$(BLUE)Nettoyage...$(NC)"
	@rm -f *.log pingpong 2>/dev/null || true
	@echo "$(GREEN)✓ Nettoyage terminé$(NC)"

.DEFAULT_GOAL := help
