#!/usr/bin/env Rscript
# Script 4 : Génération des courbes de performance
# Usage: Rscript 4_generate_plots.R <results_directory>

# Charger les bibliothèques
suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(scales)
})

cat("============================================\n")
cat("  SCRIPT 4 : GÉNÉRATION DES COURBES\n")
cat("============================================\n\n")

# Récupérer le répertoire de résultats
args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0) {
  stop("Usage: Rscript 4_generate_plots.R <results_directory>")
}

results_dir <- args[1]
csv_file <- file.path(results_dir, "summary.csv")

if (!file.exists(csv_file)) {
  stop(paste("Fichier CSV introuvable:", csv_file))
}

cat("Lecture des données depuis:", csv_file, "\n\n")

# Lire les données
data <- read.csv(csv_file, stringsAsFactors = FALSE)

# Nettoyer les données (supprimer les lignes avec RTT=0)
data <- data %>% filter(rtt_ms > 0)

cat("Nombre de mesures:", nrow(data), "\n")
cat("Tailles testées:", unique(data$size_bytes), "\n\n")

# Calculer les statistiques par taille
stats <- data %>%
  group_by(size_bytes) %>%
  summarise(
    mean_rtt = mean(rtt_ms, na.rm = TRUE),
    sd_rtt = sd(rtt_ms, na.rm = TRUE),
    median_rtt = median(rtt_ms, na.rm = TRUE),
    min_rtt = min(rtt_ms, na.rm = TRUE),
    max_rtt = max(rtt_ms, na.rm = TRUE),
    n = n(),
    .groups = 'drop'
  ) %>%
  mutate(
    se_rtt = sd_rtt / sqrt(n),
    ci_lower = mean_rtt - 1.96 * se_rtt,
    ci_upper = mean_rtt + 1.96 * se_rtt,
    latency_ms = mean_rtt / 2
  )

cat("Statistiques résumées:\n")
print(stats, n = Inf)
cat("\n")

# ====================
# GRAPHIQUE 1 : RTT vs Taille (log-log)
# ====================
cat("📊 Génération: RTT vs Taille (log-log)...\n")

p1 <- ggplot(data, aes(x = size_bytes, y = rtt_ms)) +
  geom_point(alpha = 0.3, color = "steelblue", size = 1.5) +
  geom_line(data = stats, aes(y = mean_rtt), color = "red", size = 1.2) +
  geom_ribbon(data = stats, aes(y = mean_rtt, ymin = ci_lower, ymax = ci_upper), 
              alpha = 0.2, fill = "red") +
  scale_x_log10(
    labels = scales::comma,
    breaks = c(1, 1024, 10240, 102400, 1048576, 10485760)
  ) +
  scale_y_log10(
    labels = function(x) sprintf("%.2f", x)
  ) +
  labs(
    title = "Round-Trip Time (RTT) en fonction de la taille du message",
    subtitle = "Points individuels + moyenne avec IC 95% (échelle log-log)",
    x = "Taille du message (octets)",
    y = "RTT (ms)"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 10),
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

output_file_1 <- file.path(results_dir, "1_rtt_vs_size.png")
ggsave(output_file_1, p1, width = 10, height = 6, dpi = 300)
cat("   ✅ Sauvegardé:", output_file_1, "\n")

# ====================
# GRAPHIQUE 2 : Latence vs Taille
# ====================
cat("📊 Génération: Latence vs Taille...\n")

p2 <- ggplot(stats, aes(x = size_bytes, y = latency_ms)) +
  geom_line(color = "darkgreen", size = 1.2) +
  geom_point(color = "darkgreen", size = 3) +
  scale_x_log10(
    labels = scales::comma,
    breaks = c(1, 1024, 10240, 102400, 1048576, 10485760)
  ) +
  labs(
    title = "Latence (RTT/2) en fonction de la taille du message",
    subtitle = "Latence unidirectionnelle estimée",
    x = "Taille du message (octets, échelle log)",
    y = "Latence (ms)"
  ) +
  theme_minimal(base_size = 12) +
  theme(
    plot.title = element_text(face = "bold", size = 14),
    plot.subtitle = element_text(size = 10),
    axis.text.x = element_text(angle = 45, hjust = 1)
  )

output_file_2 <- file.path(results_dir, "2_latency_vs_size.png")
ggsave(output_file_2, p2, width = 10, height = 6, dpi = 300)
cat("   ✅ Sauvegardé:", output_file_2, "\n")

# ====================
# GRAPHIQUE 3 : Débit vs Taille
# ====================
cat("📊 Génération: Débit vs Taille...\n")

if (nrow(stats) > 1) {
  rtt_size1 <- stats$mean_rtt[stats$size_bytes == 1]
  
  throughput_data <- stats %>%
    filter(size_bytes > 1) %>%
    mutate(
      transfer_time_ms = mean_rtt - rtt_size1,
      throughput_mbps = ifelse(
        transfer_time_ms > 0,
        (size_bytes * 8) / (transfer_time_ms * 1000),
        NA
      ),
      throughput_mbps = ifelse(is.finite(throughput_mbps), throughput_mbps, NA)
    )
  
  p3 <- ggplot(throughput_data, aes(x = size_bytes, y = throughput_mbps)) +
    geom_line(color = "purple", size = 1.2) +
    geom_point(color = "purple", size = 3) +
    scale_x_log10(labels = scales::comma) +
    scale_y_continuous(labels = scales::comma) +
    labs(
      title = "Débit effectif en fonction de la taille du message",
      subtitle = paste("Débit = Taille / (RTT - RTT_size1), avec RTT_size1 =", 
                      sprintf("%.3f ms", rtt_size1)),
      x = "Taille du message (octets, échelle log)",
      y = "Débit (Mbps)"
    ) +
    theme_minimal(base_size = 12) +
    theme(
      plot.title = element_text(face = "bold", size = 14),
      plot.subtitle = element_text(size = 10),
      axis.text.x = element_text(angle = 45, hjust = 1)
    )
  
  output_file_3 <- file.path(results_dir, "3_throughput_vs_size.png")
  ggsave(output_file_3, p3, width = 10, height = 6, dpi = 300)
  cat("   ✅ Sauvegardé:", output_file_3, "\n")
}

# ====================
# GRAPHIQUE 4 : Distribution des mesures (boxplot)
# ====================
cat("📊 Génération: Distribution des mesures...\n")

# Sélectionner quelques tailles représentatives
selected_sizes <- c(1, 1024, 102400, 1048576)
data_subset <- data %>%
  filter(size_bytes %in% selected_sizes) %>%
  mutate(
    size_label = factor(
      paste(size_bytes, "bytes"),
      levels = paste(selected_sizes, "bytes")
    )
  )

if (nrow(data_subset) > 0) {
  p4 <- ggplot(data_subset, aes(x = size_label, y = rtt_ms, fill = size_label)) +
    geom_boxplot(alpha = 0.7) +
    geom_jitter(width = 0.2, alpha = 0.3, size = 1) +
    scale_fill_brewer(palette = "Set3") +
    labs(
      title = "Distribution des temps RTT pour différentes tailles",
      subtitle = "Boxplots avec points individuels",
      x = "Taille du message",
      y = "RTT (ms)"
    ) +
    theme_minimal(base_size = 12) +
    theme(
      plot.title = element_text(face = "bold", size = 14),
      plot.subtitle = element_text(size = 10),
      axis.text.x = element_text(angle = 45, hjust = 1),
      legend.position = "none"
    )
  
  output_file_4 <- file.path(results_dir, "4_rtt_distribution.png")
  ggsave(output_file_4, p4, width = 10, height = 6, dpi = 300)
  cat("   ✅ Sauvegardé:", output_file_4, "\n")
}

cat("\n============================================\n")
cat("  ✅ GÉNÉRATION DES COURBES TERMINÉE\n")
cat("============================================\n\n")
cat("Fichiers PNG générés dans:", results_dir, "\n")
cat("\nPour visualiser:\n")
cat("  ls", results_dir, "/*.png\n")
