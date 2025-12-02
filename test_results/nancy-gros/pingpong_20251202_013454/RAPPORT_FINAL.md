# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: 2025-12-02 01:43:21
**Site**: nancy
**Nœuds**: gros-38.nancy.grid5000.fr, gros-39.nancy.grid5000.fr
**Expérimentation**: pingpong_20251202_013454

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 4GB (17 tailles)

## 2. Résultats

### Performance Réseau

| Métrique | Valeur | Unité |
|----------|--------|-------|
| **Latence minimale** | 0.03 | ms |
| **RTT (size=1)** | 992.309µs | - |
| **Throughput maximal** | 3330.46 | Mbps |
| **Taille pour max throughput** | 4.0GB | - |


