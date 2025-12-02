# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: 2025-12-01 22:46:24
**Site**: nantes
**Nœuds**: econome-10.nantes.grid5000.fr, econome-17.nantes.grid5000.fr
**Expérimentation**: pingpong_20251201_223055

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 4GB (17 tailles)

## 2. Résultats

### RTT mesuré
```
1.100569ms
```
### Performance Réseau

| Métrique | Valeur | Unité |
|----------|--------|-------|
| **Latence minimale** | 0.03 | ms |
| **RTT (size=1)** | 1.100569ms | - |
| **Throughput maximal** | 6904.52 | Mbps |
| **Taille pour max throughput** | 4.0GB | - |
