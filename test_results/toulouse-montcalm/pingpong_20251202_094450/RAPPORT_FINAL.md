# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: 2025-12-02 09:55:54
**Site**: toulouse
**Nœuds**: montcalm-10.toulouse.grid5000.fr, montcalm-9.toulouse.grid5000.fr
**Expérimentation**: pingpong_20251202_094450

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 4GB (17 tailles)

## 2. Résultats

### RTT mesuré
```
1.122825ms
```
### Performance Réseau

| Métrique | Valeur | Unité |
|----------|--------|-------|
| **Latence minimale** | 0.03 | ms |
| **RTT (size=1)** | 1.122825ms | - |
| **Throughput maximal** | 5143.59 | Mbps |
| **Taille pour max throughput** | 4.0GB | - |
