#!/usr/bin/env python3
"""
Script de génération des graphiques de performance
Parcourt les CSV des 4 sites et trace les courbes de temps d'exécution
"""

import pandas as pd
import matplotlib.pyplot as plt
import numpy as np
import os
import re

# Configuration
RESULTS_DIR = os.path.join(os.path.dirname(__file__), '..', 'results')
SITES = ['lyon', 'nancy', 'strasbourg', 'toulouse']
COLORS = ['#1f77b4', '#ff7f0e', '#2ca02c', '#d62728']
MARKERS = ['o', 's', '^', 'D']

def extract_cluster_name(worker_nodes):
    """Extrait le nom du cluster depuis les noms des workers"""
    if pd.isna(worker_nodes) or worker_nodes == '':
        return 'unknown'
    # Exemple: "orion-3.lyon.grid5000.fr" -> "orion"
    first_worker = worker_nodes.split(';')[0]
    match = re.match(r'^([a-zA-Z]+)-', first_worker)
    if match:
        return match.group(1)
    return 'unknown'

def load_data():
    """Charge les données de tous les sites"""
    all_data = {}
    
    for site in SITES:
        csv_path = os.path.join(RESULTS_DIR, f'{site}.csv')
        if os.path.exists(csv_path):
            df = pd.read_csv(csv_path)
            
            # Extraire le nom du cluster
            cluster = extract_cluster_name(df['worker_nodes'].iloc[0])
            
            # Calculer moyenne et écart-type par nombre de workers
            grouped = df.groupby('num_workers')['t_execution_s'].agg(['mean', 'std', 'min', 'max'])
            
            all_data[site] = {
                'data': grouped,
                'cluster': cluster,
                'raw': df
            }
            print(f"✓ {site.capitalize():12} chargé - Cluster: {cluster}")
        else:
            print(f"✗ {site}.csv non trouvé")
    
    return all_data

def plot_execution_time(all_data):
    """Trace le graphique du temps d'exécution moyen"""
    
    fig, ax = plt.subplots(figsize=(10, 6))
    
    # Trouver min/max pour l'échelle
    all_means = []
    all_stds = []
    
    for i, (site, info) in enumerate(all_data.items()):
        data = info['data']
        cluster = info['cluster']
        
        all_means.extend(data['mean'].values)
        all_stds.extend(data['std'].values)
        
        # Tracer avec barres d'erreur
        ax.errorbar(
            data.index, 
            data['mean'], 
            yerr=data['std'],
            marker=MARKERS[i % len(MARKERS)], 
            color=COLORS[i % len(COLORS)], 
            label=f'{site.capitalize()} ({cluster})',
            capsize=4,
            capthick=1.5,
            linewidth=2,
            markersize=8
        )
    
    # Configurer les axes
    y_min = max(0, min(all_means) - max(all_stds) - 0.5)
    y_max = max(all_means) + max(all_stds) + 1
    ax.set_ylim(y_min, y_max)
    ax.set_xlim(0.5, 8.5)
    ax.set_xticks(range(1, 9))
    
    # Labels et titre
    ax.set_xlabel('Nombre de workers', fontsize=12)
    ax.set_ylabel('Temps d\'exécution moyen (s)', fontsize=12)
    ax.set_title('Temps d\'exécution vs Nombre de workers\n(File Indexing - 21 tâches)', fontsize=14)
    
    # Légende et grille
    ax.legend(loc='upper right', fontsize=10)
    ax.grid(True, alpha=0.3, linestyle='--')
    
    # Sauvegarder
    output_path = os.path.join(RESULTS_DIR, 'execution_time.png')
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"\n✓ Graphique sauvegardé: {output_path}")
    
    return fig

def plot_speedup(all_data):
    """Trace le graphique du speedup"""
    
    fig, ax = plt.subplots(figsize=(10, 6))
    
    for i, (site, info) in enumerate(all_data.items()):
        data = info['data']
        cluster = info['cluster']
        
        # Calculer speedup: S(n) = T(1) / T(n)
        t1 = data.loc[1, 'mean']
        speedup = t1 / data['mean']
        
        ax.plot(
            data.index, 
            speedup,
            marker=MARKERS[i % len(MARKERS)], 
            color=COLORS[i % len(COLORS)], 
            label=f'{site.capitalize()} ({cluster})',
            linewidth=2,
            markersize=8
        )
    
    # Speedup idéal
    ax.plot(range(1, 9), range(1, 9), 'k--', alpha=0.5, linewidth=1.5, label='Speedup idéal')
    
    # Configurer les axes
    ax.set_xlim(0.5, 8.5)
    ax.set_ylim(0, 9)
    ax.set_xticks(range(1, 9))
    ax.set_yticks(range(0, 10))
    
    # Labels et titre
    ax.set_xlabel('Nombre de workers', fontsize=12)
    ax.set_ylabel('Speedup S(n) = T(1)/T(n)', fontsize=12)
    ax.set_title('Speedup vs Nombre de workers\n(File Indexing - 21 tâches)', fontsize=14)
    
    # Légende et grille
    ax.legend(loc='upper left', fontsize=10)
    ax.grid(True, alpha=0.3, linestyle='--')
    
    # Sauvegarder
    output_path = os.path.join(RESULTS_DIR, 'speedup.png')
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"✓ Graphique sauvegardé: {output_path}")
    
    return fig

def plot_efficiency(all_data):
    """Trace le graphique de l'efficacité"""
    
    fig, ax = plt.subplots(figsize=(10, 6))
    
    for i, (site, info) in enumerate(all_data.items()):
        data = info['data']
        cluster = info['cluster']
        
        # Calculer efficacité: E(n) = S(n) / n = T(1) / (n * T(n))
        t1 = data.loc[1, 'mean']
        speedup = t1 / data['mean']
        efficiency = (speedup / data.index) * 100
        
        ax.plot(
            data.index, 
            efficiency,
            marker=MARKERS[i % len(MARKERS)], 
            color=COLORS[i % len(COLORS)], 
            label=f'{site.capitalize()} ({cluster})',
            linewidth=2,
            markersize=8
        )
    
    # Efficacité idéale
    ax.axhline(y=100, color='k', linestyle='--', alpha=0.5, linewidth=1.5, label='Efficacité idéale (100%)')
    
    # Configurer les axes
    ax.set_xlim(0.5, 8.5)
    ax.set_ylim(0, 110)
    ax.set_xticks(range(1, 9))
    
    # Labels et titre
    ax.set_xlabel('Nombre de workers', fontsize=12)
    ax.set_ylabel('Efficacité E(n) = S(n)/n (%)', fontsize=12)
    ax.set_title('Efficacité vs Nombre de workers\n(File Indexing - 21 tâches)', fontsize=14)
    
    # Légende et grille
    ax.legend(loc='upper right', fontsize=10)
    ax.grid(True, alpha=0.3, linestyle='--')
    
    # Sauvegarder
    output_path = os.path.join(RESULTS_DIR, 'efficiency.png')
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"✓ Graphique sauvegardé: {output_path}")
    
    return fig

def plot_all_in_one(all_data):
    """Trace les 3 graphiques dans une seule figure"""
    
    fig, axes = plt.subplots(1, 3, figsize=(18, 5))
    
    # ===== Graphique 1: Temps d'exécution =====
    ax1 = axes[0]
    for i, (site, info) in enumerate(all_data.items()):
        data = info['data']
        cluster = info['cluster']
        ax1.errorbar(
            data.index, data['mean'], yerr=data['std'],
            marker=MARKERS[i % len(MARKERS)], color=COLORS[i % len(COLORS)],
            label=f'{site.capitalize()} ({cluster})', capsize=3, linewidth=2, markersize=7
        )
    ax1.set_xlabel('Nombre de workers', fontsize=11)
    ax1.set_ylabel('Temps d\'exécution (s)', fontsize=11)
    ax1.set_title('Temps d\'exécution', fontsize=12, fontweight='bold')
    ax1.legend(fontsize=9)
    ax1.grid(True, alpha=0.3)
    ax1.set_xticks(range(1, 9))
    
    # ===== Graphique 2: Speedup =====
    ax2 = axes[1]
    for i, (site, info) in enumerate(all_data.items()):
        data = info['data']
        cluster = info['cluster']
        t1 = data.loc[1, 'mean']
        speedup = t1 / data['mean']
        ax2.plot(data.index, speedup, marker=MARKERS[i % len(MARKERS)], 
                 color=COLORS[i % len(COLORS)], label=f'{site.capitalize()} ({cluster})',
                 linewidth=2, markersize=7)
    ax2.plot(range(1, 9), range(1, 9), 'k--', alpha=0.5, label='Idéal')
    ax2.set_xlabel('Nombre de workers', fontsize=11)
    ax2.set_ylabel('Speedup S(n)', fontsize=11)
    ax2.set_title('Speedup', fontsize=12, fontweight='bold')
    ax2.legend(fontsize=9)
    ax2.grid(True, alpha=0.3)
    ax2.set_xticks(range(1, 9))
    
    # ===== Graphique 3: Efficacité =====
    ax3 = axes[2]
    for i, (site, info) in enumerate(all_data.items()):
        data = info['data']
        cluster = info['cluster']
        t1 = data.loc[1, 'mean']
        speedup = t1 / data['mean']
        efficiency = (speedup / data.index) * 100
        ax3.plot(data.index, efficiency, marker=MARKERS[i % len(MARKERS)],
                 color=COLORS[i % len(COLORS)], label=f'{site.capitalize()} ({cluster})',
                 linewidth=2, markersize=7)
    ax3.axhline(y=100, color='k', linestyle='--', alpha=0.5, label='Idéal (100%)')
    ax3.set_xlabel('Nombre de workers', fontsize=11)
    ax3.set_ylabel('Efficacité (%)', fontsize=11)
    ax3.set_title('Efficacité', fontsize=12, fontweight='bold')
    ax3.legend(fontsize=9)
    ax3.grid(True, alpha=0.3)
    ax3.set_xticks(range(1, 9))
    
    # Titre global
    fig.suptitle('Performances du File Indexing Distribué sur Grid5000\n(21 tâches, 5 mesures par configuration)', 
                 fontsize=14, fontweight='bold', y=1.02)
    
    # Sauvegarder
    output_path = os.path.join(RESULTS_DIR, 'performances_all.png')
    plt.tight_layout()
    plt.savefig(output_path, dpi=150, bbox_inches='tight')
    print(f"✓ Graphique combiné sauvegardé: {output_path}")
    
    return fig

def print_summary(all_data):
    """Affiche un tableau résumé des performances"""
    
    print("\n" + "="*80)
    print("TABLEAU RÉSUMÉ DES PERFORMANCES")
    print("="*80)
    print(f"{'Site':<12} {'Cluster':<12} {'T(1)':<10} {'T(max)':<10} {'Workers':<8} {'Speedup':<10} {'Efficacité':<10}")
    print("-"*80)
    
    for site, info in all_data.items():
        data = info['data']
        cluster = info['cluster']
        
        # Trouver min et max workers disponibles
        min_workers = data.index.min()
        max_workers = data.index.max()
        
        t1 = data.loc[min_workers, 'mean']
        t_max = data.loc[max_workers, 'mean']
        speedup = t1 / t_max
        efficiency = (speedup / max_workers) * 100
        
        print(f"{site.capitalize():<12} {cluster:<12} {t1:<10.3f} {t_max:<10.3f} {max_workers:<8} {speedup:<10.2f} {efficiency:<10.1f}%")
    
    print("="*80)

def main():
    print("="*60)
    print("GÉNÉRATION DES GRAPHIQUES DE PERFORMANCE")
    print("="*60)
    print()
    
    # Charger les données
    all_data = load_data()
    
    if not all_data:
        print("\n✗ Aucune donnée trouvée!")
        return
    
    print()
    
    # Générer les graphiques
    plot_execution_time(all_data)
    plot_speedup(all_data)
    plot_efficiency(all_data)
    plot_all_in_one(all_data)
    
    # Afficher le résumé
    print_summary(all_data)
    
    print("\n✓ Tous les graphiques ont été générés dans le dossier 'results/'")

if __name__ == '__main__':
    main()
