# Rapport d'Expérimentation - Ping-Pong RPC sur Grid5000

**Date**: 2025-12-02 01:16:08
**Site**: strasbourg
**Nœuds**: fleckenstein-6.strasbourg.grid5000.fr, fleckenstein-8.strasbourg.grid5000.fr
**Expérimentation**: pingpong_20251202_010720

---

## 1. Configuration

- **Nombre de nœuds**: 2
- **Technologie**: Go RPC
- **Itérations par test**: 30 (+ 5 warmup)
- **Tailles testées**: 1B à 4GB (17 tailles)

## 2. Résultats

### RTT mesuré
```
1.738013ms
```

### Performance Réseau

| Métrique | Valeur | Unité |
|----------|--------|-------|
| **Latence minimale** | 0.03 | ms |
| **RTT (size=1)** | 1.738013ms | - |
| **Throughput maximal** | 3138.40 | Mbps |
| **Taille pour max throughput** | 4.0GB | - |
