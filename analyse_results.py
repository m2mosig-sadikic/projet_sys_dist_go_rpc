#!/usr/bin/env python3
"""
analyze_results.py - Analyse statistique avec matplotlib
Alternative Python sans dépendance R
"""

import sys
import os
import csv
import numpy as np
import matplotlib
matplotlib.use('Agg')  # Backend sans affichage
import matplotlib.pyplot as plt
from scipy import stats
from pathlib import Path

# ============================================================================
# FONCTIONS UTILITAIRES
# ============================================================================

def format_size(bytes_val):
    """Formater la taille en unités lisibles"""
    if bytes_val < 1024:
        return f"{bytes_val}B"
    elif bytes_val < 1024**2:
        return f"{bytes_val/1024:.1f}KB"
    elif bytes_val < 1024**3:
        return f"{bytes_val/1024**2:.1f}MB"
    else:
        return f"{bytes_val/1024**3:.1f}GB"

def read_results(results_dir):
    """Lire les résultats du CSV"""
    csv_file = Path(results_dir) / "results_summary.csv"
    
    if not csv_file.exists():
        raise FileNotFoundError(f"Fichier CSV non trouvé: {csv_file}")
    
    data = {
        'size_bytes': [],
        'iteration': [],
        'rtt_us': [],
        'latency_us': [],
        'throughput_mbps': []
    }
    
    with open(csv_file, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            try:
                data['size_bytes'].append(int(row['size_bytes']))
                data['iteration'].append(int(row['iteration']))
                data['rtt_us'].append(float(row['rtt_us']))
                data['latency_us'].append(float(row['latency_us']))
                
                # Throughput peut être vide
                tput = row['throughput_mbps'].strip()
                data['throughput_mbps'].append(float(tput) if tput else np.nan)
            except (ValueError, KeyError) as e:
                print(f"Avertissement: ligne ignorée - {e}")
                continue
    
    # Convertir en arrays numpy
    for key in data:
        data[key] = np.array(data[key])
    
    # Ajouter conversions
    data['rtt_ms'] = data['rtt_us'] / 1000
    data['latency_ms'] = data['latency_us'] / 1000
    
    print(f"✓ {len(data['size_bytes'])} mesures chargées\n")
    
    return data

# ============================================================================
# STATISTIQUES
# ============================================================================

def compute_statistics(data, results_dir):
    """Calculer les statistiques par taille"""
    print("Calcul des statistiques descriptives...")
    
    sizes = np.unique(data['size_bytes'])
    stats_data = []
    
    for size in sizes:
        mask = data['size_bytes'] == size
        size_data = {k: v[mask] for k, v in data.items()}
        
        n = len(size_data['rtt_ms'])
        rtt_mean = np.mean(size_data['rtt_ms'])
        rtt_sd = np.std(size_data['rtt_ms'], ddof=1)
        rtt_median = np.median(size_data['rtt_ms'])
        rtt_min = np.min(size_data['rtt_ms'])
        rtt_max = np.max(size_data['rtt_ms'])
        
        # Intervalle de confiance 95%
        from scipy.stats import t
        rtt_ci = t.ppf(0.975, n-1) * rtt_sd / np.sqrt(n)
        
        latency_mean = np.mean(size_data['latency_ms'])
        latency_sd = np.std(size_data['latency_ms'], ddof=1)
        latency_median = np.median(size_data['latency_ms'])
        
        # Throughput (peut contenir NaN)
        throughput_mean = np.nanmean(size_data['throughput_mbps'])
        throughput_sd = np.nanstd(size_data['throughput_mbps'], ddof=1)
        throughput_median = np.nanmedian(size_data['throughput_mbps'])
        throughput_min = np.nanmin(size_data['throughput_mbps'])
        throughput_max = np.nanmax(size_data['throughput_mbps'])
        
        stats_data.append({
            'size_bytes': size,
            'size_label': format_size(size),
            'n': n,
            'rtt_mean': rtt_mean,
            'rtt_sd': rtt_sd,
            'rtt_median': rtt_median,
            'rtt_min': rtt_min,
            'rtt_max': rtt_max,
            'rtt_ci': rtt_ci,
            'latency_mean': latency_mean,
            'latency_sd': latency_sd,
            'latency_median': latency_median,
            'throughput_mean': throughput_mean,
            'throughput_sd': throughput_sd,
            'throughput_median': throughput_median,
            'throughput_min': throughput_min,
            'throughput_max': throughput_max
        })
    
    # Sauvegarder en CSV
    csv_file = Path(results_dir) / "statistics.csv"
    with open(csv_file, 'w', newline='') as f:
        if stats_data:
            writer = csv.DictWriter(f, fieldnames=stats_data[0].keys())
            writer.writeheader()
            writer.writerows(stats_data)
    
    print(f"Statistiques sauvegardées dans statistics.csv\n")
    
    return stats_data

# ============================================================================
# GRAPHIQUES
# ============================================================================

def plot_rtt_raw(data, results_dir):
    """Graphique RTT points bruts"""
    print("Génération du graphique RTT (points bruts)...")
    
    plt.figure(figsize=(12, 8))
    plt.semilogx(data['size_bytes'], data['rtt_ms'], 'o', 
                 alpha=0.5, color='steelblue', markersize=3)
    plt.xlabel('Taille du message (bytes, échelle log)')
    plt.ylabel('RTT (ms)')
    plt.title('Round-Trip Time en fonction de la taille du message\nTous les points de mesure')
    plt.grid(True, alpha=0.3, linestyle='--')
    plt.tight_layout()
    
    plt.savefig(Path(results_dir) / 'plot_rtt_raw.png', dpi=300)
    plt.close()

def plot_rtt_ci(data, stats_data, results_dir):
    """Graphique RTT avec IC"""
    print("Génération du graphique RTT (moyenne + IC)...")
    
    sizes = [s['size_bytes'] for s in stats_data]
    means = [s['rtt_mean'] for s in stats_data]
    cis = [s['rtt_ci'] for s in stats_data]
    n = stats_data[0]['n']
    
    plt.figure(figsize=(12, 8))
    plt.semilogx(sizes, means, 'o-', color='darkblue', linewidth=2, 
                 markersize=8, label='Moyenne')
    plt.fill_between(sizes, 
                     [m - ci for m, ci in zip(means, cis)],
                     [m + ci for m, ci in zip(means, cis)],
                     alpha=0.3, color='steelblue', label='IC 95%')
    plt.xlabel('Taille du message (bytes, échelle log)')
    plt.ylabel('RTT moyen (ms)')
    plt.title(f'Round-Trip Time moyen avec intervalle de confiance 95%\nn={n} mesures par point')
    plt.legend()
    plt.grid(True, alpha=0.3, linestyle='--')
    plt.tight_layout()
    
    plt.savefig(Path(results_dir) / 'plot_rtt_ci.png', dpi=300)
    plt.close()

def plot_rtt_boxplot(data, results_dir):
    """Boxplot RTT"""
    print("Génération du boxplot RTT...")
    
    # Sélectionner quelques tailles
    selected_sizes = [1, 1024, 65536, 1048576, 16777216, 268435456, 1073741824]
    available_sizes = [s for s in selected_sizes if s in data['size_bytes']]
    
    if not available_sizes:
        print("Pas de données pour le boxplot")
        return
    
    box_data = []
    labels = []
    for size in available_sizes:
        mask = data['size_bytes'] == size
        box_data.append(data['rtt_ms'][mask])
        labels.append(format_size(size))
    
    plt.figure(figsize=(12, 8))
    bp = plt.boxplot(box_data, labels=labels, patch_artist=True)
    
    # Colorier les boîtes
    for patch in bp['boxes']:
        patch.set_facecolor('steelblue')
        patch.set_alpha(0.7)
    
    plt.ylabel('RTT (ms)')
    plt.title('Distribution du RTT pour différentes tailles de message\nMédiane, quartiles et outliers')
    plt.xticks(rotation=45, ha='right')
    plt.grid(True, alpha=0.3, linestyle='--', axis='y')
    plt.tight_layout()
    
    plt.savefig(Path(results_dir) / 'plot_rtt_boxplot.png', dpi=300)
    plt.close()

def plot_throughput(stats_data, results_dir):
    """Graphique Throughput"""
    print("Génération du graphique Throughput...")
    
    # Filtrer les valeurs valides
    valid_stats = [s for s in stats_data 
                   if not np.isnan(s['throughput_mean']) and np.isfinite(s['throughput_mean'])]
    
    if not valid_stats:
        print("Pas de données de throughput")
        return
    
    sizes = [s['size_bytes'] for s in valid_stats]
    means = [s['throughput_mean'] for s in valid_stats]
    sds = [s['throughput_sd'] for s in valid_stats]
    
    plt.figure(figsize=(12, 8))
    plt.semilogx(sizes, means, 'o-', color='darkgreen', linewidth=2, 
                 markersize=8, label='Moyenne')
    plt.errorbar(sizes, means, yerr=sds, fmt='none', 
                 ecolor='darkgreen', alpha=0.5, capsize=5)
    plt.xlabel('Taille du message (bytes, échelle log)')
    plt.ylabel('Throughput (Mbps)')
    plt.title('Throughput en fonction de la taille du message\nMoyenne ± écart-type')
    plt.legend()
    plt.grid(True, alpha=0.3, linestyle='--')
    plt.tight_layout()
    
    plt.savefig(Path(results_dir) / 'plot_throughput.png', dpi=300)
    plt.close()

def plot_affine_model(data, stats_data, results_dir):
    """Graphique modèle affine"""
    print("Génération du graphique du modèle affine...")
    
    # Régression linéaire
    mask = data['size_bytes'] > 1
    X = data['size_bytes'][mask]
    y = data['rtt_ms'][mask]
    
    if len(X) == 0:
        print("Pas assez de données pour le modèle affine")
        return
    
    # Régression
    from scipy.stats import linregress
    slope, intercept, r_value, p_value, std_err = linregress(X, y)
    
    r_squared = r_value ** 2
    bandwidth_mbps = 1 / (slope / 1000) * 8
    
    print(f"Modèle affine: RTT = {intercept:.3f} + {slope:.6f} * size")
    print(f"Latence estimée: {intercept:.3f} ms")
    print(f"Bandwidth estimée: {bandwidth_mbps:.2f} Mbps")
    print(f"R² = {r_squared:.4f}\n")
    
    # Prédictions
    sizes = np.array([s['size_bytes'] for s in stats_data])
    means = np.array([s['rtt_mean'] for s in stats_data])
    predicted = intercept + slope * sizes
    
    plt.figure(figsize=(12, 8))
    plt.semilogx(sizes, means, 'o', color='steelblue', 
                 markersize=10, label='Mesures')
    plt.semilogx(sizes, predicted, '--', color='red', 
                 linewidth=2, label='Modèle affine')
    plt.xlabel('Taille du message (bytes, échelle log)')
    plt.ylabel('RTT (ms)')
    plt.title(f'Modèle affine: RTT = Latence + Taille / Bandwidth\n'
              f'Latence = {intercept:.3f} ms, Bandwidth = {bandwidth_mbps:.2f} Mbps, R² = {r_squared:.4f}')
    plt.legend()
    plt.grid(True, alpha=0.3, linestyle='--')
    plt.tight_layout()
    
    plt.savefig(Path(results_dir) / 'plot_affine_model.png', dpi=300)
    plt.close()
    
    # Sauvegarder les paramètres
    csv_file = Path(results_dir) / "affine_model_params.csv"
    with open(csv_file, 'w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['latency_ms', 'bandwidth_mbps', 'r_squared'])
        writer.writerow([intercept, bandwidth_mbps, r_squared])

def plot_distribution(data, results_dir, size=1048576):
    """Histogramme de distribution"""
    print(f"Génération de l'histogramme pour size={size}...")
    
    mask = data['size_bytes'] == size
    rtt_vals = data['rtt_ms'][mask]
    
    if len(rtt_vals) == 0:
        print(f"Pas de données pour size={size}")
        return
    
    # Test de normalité
    shapiro_stat, shapiro_p = stats.shapiro(rtt_vals)
    
    plt.figure(figsize=(12, 8))
    n, bins, patches = plt.hist(rtt_vals, bins=30, density=True, 
                                 alpha=0.7, color='steelblue', edgecolor='white')
    
    # Courbe de densité
    from scipy.stats import gaussian_kde
    kde = gaussian_kde(rtt_vals)
    x_range = np.linspace(rtt_vals.min(), rtt_vals.max(), 100)
    plt.plot(x_range, kde(x_range), 'darkblue', linewidth=2, label='Densité')
    
    # Moyenne
    plt.axvline(rtt_vals.mean(), color='red', linestyle='--', 
                linewidth=2, label='Moyenne')
    
    plt.xlabel('RTT (ms)')
    plt.ylabel('Densité')
    plt.title(f'Distribution du RTT pour taille = {format_size(size)}\n'
              f'Test Shapiro-Wilk: W={shapiro_stat:.4f}, p={shapiro_p:.4f}')
    plt.legend()
    plt.grid(True, alpha=0.3, linestyle='--')
    plt.tight_layout()
    
    filename = f'plot_distribution_{size}.png'
    plt.savefig(Path(results_dir) / filename, dpi=300)
    plt.close()

# ============================================================================
# RAPPORT
# ============================================================================

def generate_report(results_dir, stats_data, data):
    """Générer le rapport texte"""
    print("Génération du rapport texte...")
    
    report_file = Path(results_dir) / "RAPPORT_ANALYSE.txt"
    
    with open(report_file, 'w') as f:
        f.write("=" * 80 + "\n")
        f.write("RAPPORT D'ANALYSE - PING-PONG RPC sur Grid5000\n")
        f.write("=" * 80 + "\n\n")
        
        f.write(f"Date: {Path(results_dir).name}\n")
        f.write(f"Nombre total de mesures: {len(data['size_bytes'])}\n")
        f.write(f"Nombre de tailles testées: {len(stats_data)}\n")
        f.write(f"Itérations par taille: {stats_data[0]['n']}\n\n")
        
        f.write("STATISTIQUES PAR TAILLE\n")
        f.write("-" * 80 + "\n")
        f.write(f"{'Taille':<10} {'RTT moy (ms)':<15} {'RTT σ':<10} {'Throughput (Mbps)':<20}\n")
        f.write("-" * 80 + "\n")
        
        for s in stats_data:
            tput = f"{s['throughput_mean']:.2f}" if not np.isnan(s['throughput_mean']) else "N/A"
            f.write(f"{s['size_label']:<10} {s['rtt_mean']:<15.3f} "
                   f"{s['rtt_sd']:<10.3f} {tput:<20}\n")
        
        f.write("\n" + "=" * 80 + "\n")
    
    print(f"Rapport généré: {report_file}\n")

# ============================================================================
# MAIN
# ============================================================================

def main():
    if len(sys.argv) < 2:
        print("Usage: python3 analyze_results.py <results_directory>")
        sys.exit(1)
    
    results_dir = sys.argv[1]
    
    if not os.path.isdir(results_dir):
        print(f"Erreur: Répertoire non trouvé: {results_dir}")
        sys.exit(1)
    
    print("=" * 80)
    print("ANALYSE DES RÉSULTATS PING-PONG")
    print("=" * 80)
    print()
    
    # Charger données
    data = read_results(results_dir)
    
    # Calculer statistiques
    stats_data = compute_statistics(data, results_dir)
    
    # Générer graphiques
    print("Génération des graphiques...\n")
    plot_rtt_raw(data, results_dir)
    plot_rtt_ci(data, stats_data, results_dir)
    plot_rtt_boxplot(data, results_dir)
    plot_throughput(stats_data, results_dir)
    plot_affine_model(data, stats_data, results_dir)
    
    # Histogrammes
    hist_sizes = [1, 1024, 65536, 1048576, 16777216, 67108864, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    for size in hist_sizes:
        if size in data['size_bytes']:
            plot_distribution(data, results_dir, size)
    
    # Rapport
    generate_report(results_dir, stats_data, data)
    
    print("=" * 80)
    print("✓ ANALYSE TERMINÉE")
    print("=" * 80)
    print(f"Tous les résultats sont dans: {results_dir}")

if __name__ == "__main__":
    main()
