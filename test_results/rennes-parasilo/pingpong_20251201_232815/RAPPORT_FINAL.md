# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: 2025-12-01 23:40:21
**Site**: rennes
**Nœuds**: parasilo-27.rennes.grid5000.fr, parasilo-4.rennes.grid5000.fr
**Expérimentation**: pingpong_20251201_232815

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 4GB (17 tailles)

## 2. Résultats

### RTT mesuré
```
939.863µs
```

### Performance Réseau

| Métrique | Valeur | Unité |
|----------|--------|-------|
| **Latence minimale** | 0.03 | ms |
| **RTT (size=1)** | 939.863µs | - |
| **Throughput maximal** | 5971.50 | Mbps |
| **Taille pour max throughput** | 4.0GB | - |
