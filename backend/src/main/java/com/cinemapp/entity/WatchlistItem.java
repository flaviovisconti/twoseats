package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Un film o una serie che l'utente vuole guardare in futuro
@Entity
@Table(name = "watchlist_items",
       uniqueConstraints = @UniqueConstraint(columnNames = {"user_id", "tmdb_id", "media_type"}))
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class WatchlistItem {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Column(name = "tmdb_id", nullable = false)
    private String tmdbId;

    @Column(name = "media_type", nullable = false)
    private String mediaType;

    // Copia di titolo e locandina, come nei log, per non chiamare TMDB a ogni apertura
    private String title;

    @Column(name = "poster_path")
    private String posterPath;

    // Piattaforme in abbonamento su cui era disponibile all'ultimo controllo ("8,119").
    // null = mai controllato: il primo controllo non manda avvisi
    @Column(name = "known_providers")
    private String knownProviders;

    @Column(name = "added_at", updatable = false)
    private LocalDateTime addedAt;

    @PrePersist
    void onCreate() {
        if (addedAt == null) {
            addedAt = LocalDateTime.now();
        }
    }
}
