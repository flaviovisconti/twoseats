package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Fin dove è arrivato un utente in una serie TV
@Entity
@Table(name = "series_progress",
       uniqueConstraints = @UniqueConstraint(columnNames = {"user_id", "tmdb_id"}))
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class SeriesProgress {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Column(name = "tmdb_id", nullable = false)
    private String tmdbId;

    // Copia di titolo e locandina, per la riga "Continua a guardare"
    private String title;

    @Column(name = "poster_path")
    private String posterPath;

    // Ultimo episodio visto
    @Column(name = "last_season")
    private Integer lastSeason;

    @Column(name = "last_episode")
    private Integer lastEpisode;

    // Prossimo episodio già uscito; null = in pari con le uscite
    @Column(name = "next_season")
    private Integer nextSeason;

    @Column(name = "next_episode")
    private Integer nextEpisode;

    // Ultima stagione uscita al momento dell'ultimo controllo: serve per avvisare delle nuove
    @Column(name = "aired_seasons")
    private Integer airedSeasons;

    @Column(name = "updated_at")
    private LocalDateTime updatedAt;

    public boolean isCaughtUp() {
        return nextSeason == null;
    }

    @PrePersist
    @PreUpdate
    void touch() {
        updatedAt = LocalDateTime.now();
    }
}
