#!/usr/bin/env python3
"""
Comparaison Modèle Théorique vs Expérimental - Nancy (Gros)
Échelle en millisecondes pour mieux voir les écarts
"""

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
from pathlib import Path

# ============================================================================
# PARAMÈTRES MESURÉS
# ============================================================================

# Ping-pong FILE (depuis nancy_gros.csv)
L_FILE_MS = 1.17
L_FILE_S = L_FILE_MS / 1000

B_FILE_MB_S = 200
B_FILE_BYTES_S = B_FILE_MB_S * 1024 * 1024

# Ping-pong MESSAGE (RTT pour RPC) - Gros cluster
RTT_MSG_MS = 0.250
RTT_MSG_S = RTT_MSG_MS / 1000

# Application
T_LAUNCH_S = 2.5

# Fichiers
N_FILES = 20
SIZE_MIN_KB = 50
SIZE_MAX_KB = 500

def get_file_sizes_bytes():
    sizes = []
    step = (SIZE_MAX_KB - SIZE_MIN_KB) / (N_FILES - 1)
    for i in range(N_FILES):
        size_kb = SIZE_MIN_KB + i * step
        sizes.append(size_kb * 1024)
    return sizes

# ============================================================================
# CALIBRATION DU TEMPS CPU
# ============================================================================

def calibrate_cpu_time(t_exec_1_worker):
    sizes = get_file_sizes_bytes()
    t_io_total = sum(L_FILE_S + s / B_FILE_BYTES_S for s in sizes)
    t_global = L_FILE_S
    t_comm_1 = 42 * RTT_MSG_S
    t_cpu_total = t_exec_1_worker - t_io_total - t_global - t_comm_1
    total_size = sum(sizes)
    k = t_cpu_total / total_size
    return k

# ============================================================================
# MODÈLE THÉORIQUE
# ============================================================================

def t_tache(size_bytes, k_cpu):
    t_io = L_FILE_S + size_bytes / B_FILE_BYTES_S
    t_cpu = k_cpu * size_bytes
    return t_io + t_cpu

def t_parallel(n_workers, k_cpu):
    sizes = get_file_sizes_bytes()
    total_time = sum(t_tache(s, k_cpu) for s in sizes)
    return total_time / n_workers

def t_global():
    return L_FILE_S

def t_comm(n_workers):
    return (42 * RTT_MSG_S) / n_workers

def t_exec_theo(n_workers, k_cpu):
    return t_parallel(n_workers, k_cpu) + t_global() + t_comm(n_workers)

# ============================================================================
# DONNÉES EXPÉRIMENTALES
# ============================================================================

def load_experimental_data(csv_path):
    df = pd.read_csv(csv_path)
    stats = df.groupby('num_workers').agg({
        't_launch_s': ['mean', 'std'],
        't_execution_s': ['mean', 'std'],
        't_total_s': ['mean', 'std']
    }).reset_index()
    stats.columns = ['num_workers', 
                     't_launch_mean', 't_launch_std',
                     't_execution_mean', 't_execution_std',
                     't_total_mean', 't_total_std']
    return stats

# ============================================================================
# GRAPHIQUES
# ============================================================================

def plot_comparison(exp_data, k_cpu, output_path):
    """Trace la comparaison avec échelle en ms"""
    
    workers = exp_data['num_workers'].values
    
    # Temps en millisecondes
    t_exp_ms = exp_data['t_execution_mean'].values * 1000
    t_exp_std_ms = exp_data['t_execution_std'].values * 1000
    t_theo_ms = np.array([t_exec_theo(n, k_cpu) * 1000 for n in workers])
    
    fig, axes = plt.subplots(1, 2, figsize=(14, 6))
    
    # === Graphique 1 : Temps d'exécution (échelle log) ===
    ax1 = axes[0]
    
    ax1.errorbar(workers, t_exp_ms, 
                 yerr=t_exp_std_ms,
                 marker='o', color='#1f77b4', linewidth=2, markersize=10,
                 capsize=5, capthick=2, label='Expérimental', zorder=5)
    
    ax1.plot(workers, t_theo_ms, 
             marker='s', color='#d62728', linewidth=2, markersize=10,
             linestyle='--', label='Modèle théorique', zorder=4)
    
    # Remplir la zone entre les deux courbes pour visualiser l'écart
    ax1.fill_between(workers, t_exp_ms, t_theo_ms, alpha=0.3, color='gray', label='Écart')
    
    ax1.set_yscale('log')
    ax1.set_xlabel('Nombre de workers', fontsize=12)
    ax1.set_ylabel('Temps d\'exécution (ms) - échelle log', fontsize=12)
    ax1.set_title('Temps d\'exécution - Nancy (Gros)\nModèle calibré sur T(1)', fontsize=13)
    ax1.legend(fontsize=10, loc='upper right')
    ax1.grid(True, alpha=0.3, which='both')
    ax1.set_xticks(workers)
    
    # Ajouter les valeurs sur les points
    for i, (w, te, tt) in enumerate(zip(workers, t_exp_ms, t_theo_ms)):
        ax1.annotate(f'{te:.0f}', (w, te), textcoords="offset points", 
                     xytext=(0, 10), ha='center', fontsize=8, color='#1f77b4')
        ax1.annotate(f'{tt:.0f}', (w, tt), textcoords="offset points", 
                     xytext=(0, -15), ha='center', fontsize=8, color='#d62728')
    
    # === Graphique 2 : Écart absolu en ms ===
    ax2 = axes[1]
    
    ecart_ms = t_exp_ms - t_theo_ms
    ecart_pct = (ecart_ms / t_exp_ms) * 100
    
    colors = ['#2ca02c' if abs(e) < 20 else '#ff7f0e' if abs(e) < 30 else '#d62728' for e in ecart_pct]
    bars = ax2.bar(workers, ecart_ms, color=colors, edgecolor='black', linewidth=1)
    
    ax2.axhline(y=0, color='black', linewidth=2)
    
    # Annotations
    for bar, e_ms, e_pct in zip(bars, ecart_ms, ecart_pct):
        height = bar.get_height()
        ax2.annotate(f'{e_ms:.0f} ms\n({e_pct:+.1f}%)',
                     xy=(bar.get_x() + bar.get_width()/2, height),
                     xytext=(0, 5 if height >= 0 else -25),
                     textcoords="offset points",
                     ha='center', va='bottom' if height >= 0 else 'top',
                     fontsize=9, fontweight='bold')
    
    ax2.set_xlabel('Nombre de workers', fontsize=12)
    ax2.set_ylabel('Écart (T_exp - T_théo) en ms', fontsize=12)
    ax2.set_title('Écart Modèle vs Expérimental\n(positif = modèle sous-estime)', fontsize=13)
    ax2.grid(True, alpha=0.3, axis='y')
    ax2.set_xticks(workers)
    
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"✓ Graphique sauvegardé: {output_path}")

def print_comparison_table(exp_data, k_cpu):
    workers = exp_data['num_workers'].values
    
    print("\n" + "="*95)
    print("COMPARAISON MODÈLE THÉORIQUE vs EXPÉRIMENTAL - Nancy (Gros)")
    print("="*95)
    print(f"{'Workers':<8} {'T_exp (ms)':<12} {'T_théo (ms)':<12} {'Écart (ms)':<12} {'Écart (%)':<10} {'Speedup':<10} {'Efficacité':<12}")
    print("-"*95)
    
    t_exp_1 = exp_data[exp_data['num_workers'] == 1]['t_execution_mean'].values[0]
    
    for _, row in exp_data.iterrows():
        n = int(row['num_workers'])
        t_exp_s = row['t_execution_mean']
        t_theo_s = t_exec_theo(n, k_cpu)
        
        t_exp_ms = t_exp_s * 1000
        t_theo_ms = t_theo_s * 1000
        ecart_ms = t_exp_ms - t_theo_ms
        ecart_pct = (ecart_ms / t_exp_ms) * 100
        speedup = t_exp_1 / t_exp_s
        efficacite = (speedup / n) * 100
        
        print(f"{n:<8} {t_exp_ms:<12.1f} {t_theo_ms:<12.1f} {ecart_ms:<+12.1f} {ecart_pct:<+10.1f} {speedup:<10.2f} {efficacite:<12.1f}%")
    
    print("="*95)

def print_parameters(k_cpu):
    sizes = get_file_sizes_bytes()
    total_size = sum(sizes)
    avg_size = total_size / N_FILES
    t_io_avg = L_FILE_S + avg_size / B_FILE_BYTES_S
    t_cpu_avg = k_cpu * avg_size
    
    print("\n" + "="*85)
    print("PARAMÈTRES DU MODÈLE THÉORIQUE")
    print("="*85)
    print(f"{'Paramètre':<20} {'Source':<30} {'Valeur':<20}")
    print("-"*85)
    print(f"{'L_file':<20} {'Ping-pong FILE (size=1)':<30} {L_FILE_MS:.3f} ms")
    print(f"{'B_file':<20} {'Ping-pong FILE (régression)':<30} {B_FILE_MB_S:.1f} MB/s")
    print(f"{'RTT_msg':<20} {'Ping-pong MESSAGE':<30} {RTT_MSG_MS:.3f} ms")
    print(f"{'T_launch':<20} {'Mesuré (CSV)':<30} {T_LAUNCH_S:.3f} s")
    print(f"{'k_cpu':<20} {'Calibré sur T_exec(1)':<30} {k_cpu*1e6:.3f} µs/byte")
    print("-"*85)
    print(f"{'Fichiers':<20} {'20 docs':<30} {SIZE_MIN_KB} KB → {SIZE_MAX_KB} KB")
    print(f"{'Taille totale':<20} {'':<30} {total_size/(1024*1024):.2f} MB")
    print("-"*85)
    print(f"{'T_IO moyen/tâche':<20} {'L + Size/B':<30} {t_io_avg*1000:.2f} ms")
    print(f"{'T_CPU moyen/tâche':<20} {'k × Size':<30} {t_cpu_avg*1000:.2f} ms")
    print(f"{'Ratio CPU/IO':<20} {'':<30} {t_cpu_avg/t_io_avg:.1f}x")
    print("="*85)
    
    print("\n⚠️  NOTE: Le modèle est calibré sur T_exec(1), donc il est 'parfait' pour n=1.")
    print("    Les écarts pour n>1 révèlent les effets non modélisés:")
    print("    - Déséquilibre de charge entre workers")
    print("    - Contention sur le master")
    print("    - Variabilité réseau/système")

# ============================================================================
# MAIN
# ============================================================================

def main():
    print("="*60)
    print("  COMPARAISON THÉORIQUE vs EXPÉRIMENTAL - Nancy")
    print("="*60)
    
    csv_path = Path(__file__).parent.parent / 'results' / 'nancy.csv'
    
    if not csv_path.exists():
        print(f"\n✗ Fichier non trouvé: {csv_path}")
        return
    
    exp_data = load_experimental_data(csv_path)
    
    # Calibrer k_cpu
    t_exec_1 = exp_data[exp_data['num_workers'] == 1]['t_execution_mean'].values[0]
    k_cpu = calibrate_cpu_time(t_exec_1)
    
    print_parameters(k_cpu)
    print_comparison_table(exp_data, k_cpu)
    
    output_path = csv_path.parent / 'theo_vs_exp_nancy.png'
    plot_comparison(exp_data, k_cpu, output_path)
    
    print("\n✓ Terminé!")

if __name__ == '__main__':
    main()
