# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: 2025-12-02 10:04:06
**Site**: lyon
**Nœuds**: orion-4.lyon.grid5000.fr, taurus-3.lyon.grid5000.fr
**Expérimentation**: pingpong_20251202_094719

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 4GB (17 tailles)

## 2. Résultats

### RTT mesuré
```
856.366µs
```
### Performance Réseau

| Métrique | Valeur | Unité |
|----------|--------|-------|
| **Latence minimale** | 0.03 | ms |
| **RTT (size=1)** | 856.366µs | - |
| **Throughput maximal** | 7091.55 | Mbps |
| **Taille pour max throughput** | 4.0GB | - |