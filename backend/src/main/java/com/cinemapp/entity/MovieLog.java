package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "movie_logs")
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class MovieLog {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Column(name = "tmdb_id", nullable = false)
    private String tmdbId;

    // "movie" o "tv". I log creati prima di questo campo valgono come film (null)
    @Column(name = "media_type")
    private String mediaType;

    // Copia di titolo e locandina presa da TMDB al momento del log,
    // così il feed non deve chiamare TMDB per ogni post
    @Column(name = "movie_title")
    private String movieTitle;

    @Column(name = "poster_path")
    private String posterPath;

    // Dati per le statistiche, presi da TMDB una volta sola.
    // genreIds null = non ancora recuperati; "" = recuperati ma TMDB non ne indica
    @Column(name = "genre_ids")
    private String genreIds;

    private String director;       // regista (film) o ideatore (serie)

    @Column(name = "runtime_minutes")
    private Integer runtimeMinutes; // solo film

    @Column(name = "watch_date")
    private LocalDate watchDate;

    private Double rating;

    @Column(name = "is_rewatch")
    private Boolean isRewatch;

    // Titolo scelto insieme nel Match: gli username degli altri, es. "anna,bruno"
    @Column(name = "watched_with")
    private String watchedWith;

    // Momento di pubblicazione del post (nullable: i log creati prima di questo campo non ce l'hanno)
    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    public String mediaTypeOrDefault() {
        return "tv".equals(mediaType) ? "tv" : "movie";
    }

    // Impostato automaticamente al primo salvataggio
    @PrePersist
    void onCreate() {
        if (createdAt == null) {
            createdAt = LocalDateTime.now();
        }
    }
}
