#!/usr/bin/env python3
"""
Analyse des résultats Ping-Pong FILE
Génère 2 graphiques : Latence et Débit par site
Utilise uniquement les données mesurées (pas d'extrapolation)
"""

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
from pathlib import Path

# Configuration
SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_DIR = SCRIPT_DIR.parent
RESULTS_DIR = PROJECT_DIR / 'results'

# Couleurs et marqueurs pour chaque site
COLORS = ['#1f77b4', '#ff7f0e', '#2ca02c', '#d62728', '#9467bd', '#8c564b']
MARKERS = ['o', 's', '^', 'D', 'v', 'p']

def load_all_results():
    """Charge tous les CSV de résultats"""
    all_data = {}
    
    for csv_file in RESULTS_DIR.glob('*.csv'):
        site_cluster = csv_file.stem
        
        try:
            df = pd.read_csv(csv_file)
            
            if 'size_bytes' not in df.columns or 'time_ns' not in df.columns:
                continue
            
            # Nettoyer les données
            df = df[pd.to_numeric(df['time_ns'], errors='coerce').notna()]
            df['time_ns'] = pd.to_numeric(df['time_ns'])
            
            if len(df) == 0:
                continue
            
            # Stats par taille
            stats = df.groupby('size_bytes')['time_ns'].agg(['mean', 'std', 'count']).reset_index()
            stats.columns = ['size_bytes', 'time_ns_mean', 'time_ns_std', 'count']
            stats['time_ms_mean'] = stats['time_ns_mean'] / 1_000_000
            stats['time_ms_std'] = stats['time_ns_std'] / 1_000_000
            
            parts = site_cluster.split('_')
            site = parts[0].capitalize()
            cluster = parts[1].capitalize() if len(parts) > 1 else ''
            
            all_data[site_cluster] = {
                'stats': stats,
                'site': site,
                'cluster': cluster,
                'label': f"{site} ({cluster})" if cluster else site
            }
            
            print(f"  ✓ {csv_file.name}: {len(stats)} tailles")
            
        except Exception as e:
            print(f"  ✗ Erreur {csv_file.name}: {e}")
    
    return all_data

def plot_latency(all_data, output_path):
    """Graphique 1 : Latence vs Taille"""
    
    fig, ax = plt.subplots(figsize=(12, 7))
    
    for i, (site_cluster, data) in enumerate(all_data.items()):
        stats = data['stats']
        color = COLORS[i % len(COLORS)]
        marker = MARKERS[i % len(MARKERS)]
        
        ax.errorbar(
            stats['size_bytes'], 
            stats['time_ms_mean'],
            yerr=stats['time_ms_std'],
            marker=marker,
            color=color,
            label=data['label'],
            capsize=3,
            linewidth=2,
            markersize=8
        )
    
    ax.set_xscale('log')
    ax.set_yscale('log')
    ax.set_xlabel('Taille du fichier (bytes)', fontsize=12)
    ax.set_ylabel('Temps de transfert (ms)', fontsize=12)
    ax.set_title('Ping-Pong FILE : Latence vs Taille du fichier\n(Lecture + Envoi RPC + Écriture)', fontsize=14)
    ax.legend(loc='upper left', fontsize=10)
    ax.grid(True, alpha=0.3, which='both')
    
    ax.set_xticks([1, 1024, 10240, 102400, 1048576, 10485760, 104857600])
    ax.set_xticklabels(['1B', '1KB', '10KB', '100KB', '1MB', '10MB', '100MB'])
    
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"✓ Graphique latence: {output_path}")

def plot_throughput(all_data, output_path):
    """Graphique 2 : Débit vs Taille (Débit = Size / Temps)"""
    
    fig, ax = plt.subplots(figsize=(12, 7))
    
    for i, (site_cluster, data) in enumerate(all_data.items()):
        stats = data['stats']
        color = COLORS[i % len(COLORS)]
        marker = MARKERS[i % len(MARKERS)]
        
        sizes = stats['size_bytes'].values
        times_ns = stats['time_ns_mean'].values
        
        # Débit = Size / Temps (en MB/s)
        times_s = times_ns / 1e9
        throughput_mb_s = (sizes / times_s) / (1024 * 1024)
        
        ax.semilogx(
            sizes,
            throughput_mb_s,
            marker=marker,
            color=color,
            label=data['label'],
            linewidth=2,
            markersize=8
        )
    
    ax.set_xlabel('Taille du fichier (bytes)', fontsize=12)
    ax.set_ylabel('Débit (MB/s)', fontsize=12)
    ax.set_title('Ping-Pong FILE : Débit vs Taille du fichier\nDébit = Size / Temps', fontsize=14)
    ax.legend(loc='lower right', fontsize=10)
    ax.grid(True, alpha=0.3, which='both')
    
    ax.set_xticks([1, 1024, 10240, 102400, 1048576, 10485760, 104857600])
    ax.set_xticklabels(['1B', '1KB', '10KB', '100KB', '1MB', '10MB', '100MB'])
    
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"✓ Graphique débit: {output_path}")


def main():
    print("="*60)
    print("  ANALYSE PING-PONG FILE")
    print("="*60)
    
    print("\nChargement...")
    all_data = load_all_results()
    
    if not all_data:
        print("Aucune donnée!")
        return
    
    print()
    plot_latency(all_data, RESULTS_DIR / 'pingpong_latency.png')
    plot_throughput(all_data, RESULTS_DIR / 'pingpong_throughput.png')
    print("\n Terminé")

if __name__ == '__main__':
    main()
