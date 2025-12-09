#!/usr/bin/env python3
"""
Génération des graphiques de performance pour le projet makefile distribué
"""

import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns
import sys
import glob
from pathlib import Path

sns.set_style("whitegrid")
plt.rcParams['figure.figsize'] = (12, 6)

def plot_latency(results_dir):
    """Graphique de latence minimale RPC"""
    files = glob.glob(f"{results_dir}/latency_empty_*.csv")
    if not files:
        print("⚠️  Aucun fichier de latence trouvé")
        return
    
    df = pd.read_csv(files[0])
    
    plt.figure()
    sns.boxplot(data=df, x='worker', y='latency_ms')
    plt.title('Latence RPC minimale (commande vide)', fontsize=14, fontweight='bold')
    plt.xlabel('Worker')
    plt.ylabel('Latence (ms)')
    plt.xticks(rotation=45, ha='right')
    plt.tight_layout()
    plt.savefig(f"{results_dir}/latency_boxplot.png", dpi=300)
    print(f"✅ Graphique sauvegardé: {results_dir}/latency_boxplot.png")
    
    # Stats
    print("\n📊 Statistiques de latence:")
    print(df.groupby('worker')['latency_ms'].describe())

def plot_throughput(results_dir):
    """Graphique de débit (latence vs taille message)"""
    files = glob.glob(f"{results_dir}/throughput_*.csv")
    if not files:
        print("⚠️  Aucun fichier de débit trouvé")
        return
    
    df = pd.read_csv(files[0])
    
    # Moyenne par worker et taille
    agg = df.groupby(['worker', 'size_bytes'])['latency_ms'].mean().reset_index()
    
    plt.figure()
    for worker in agg['worker'].unique():
        data = agg[agg['worker'] == worker]
        plt.plot(data['size_bytes'], data['latency_ms'], marker='o', label=worker)
    
    plt.xscale('log')
    plt.title('Débit RPC (latence vs taille du message)', fontsize=14, fontweight='bold')
    plt.xlabel('Taille du message (bytes)')
    plt.ylabel('Latence (ms)')
    plt.legend()
    plt.grid(True, alpha=0.3)
    plt.tight_layout()
    plt.savefig(f"{results_dir}/throughput_curve.png", dpi=300)
    print(f"✅ Graphique sauvegardé: {results_dir}/throughput_curve.png")

def plot_commands(results_dir):
    """Graphique de coût par type de commande"""
    files = glob.glob(f"{results_dir}/commands_*.csv")
    if not files:
        print("⚠️  Aucun fichier de commandes trouvé")
        return
    
    df = pd.read_csv(files[0])
    
    # Conversion en numérique (gère les formats avec "ms")
    df['rpc_overhead_ms'] = pd.to_numeric(df['rpc_overhead_ms'], errors='coerce')
    
    plt.figure()
    sns.boxplot(data=df, x='command', y='rpc_overhead_ms')
    plt.title('Coût total RPC par type de commande', fontsize=14, fontweight='bold')
    plt.xlabel('Commande')
    plt.ylabel('Temps total (ms)')
    plt.xticks(rotation=45, ha='right')
    plt.tight_layout()
    plt.savefig(f"{results_dir}/commands_comparison.png", dpi=300)
    print(f"✅ Graphique sauvegardé: {results_dir}/commands_comparison.png")

def main():
    if len(sys.argv) < 2:
        print("Usage: python3 plot_results.py <results_dir>")
        sys.exit(1)
    
    results_dir = sys.argv[1]
    
    print(f"📊 Génération des graphiques depuis {results_dir}...")
    print()
    
    plot_latency(results_dir)
    print()
    plot_throughput(results_dir)
    print()
    plot_commands(results_dir)
    print()
    print("✅ Tous les graphiques ont été générés !")

if __name__ == "__main__":
    main()