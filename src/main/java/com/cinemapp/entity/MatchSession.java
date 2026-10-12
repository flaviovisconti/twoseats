package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "match_sessions")
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MatchSession {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user1_id", nullable = false)
    private User user1;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user2_id")
    private User user2;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private MatchStatus status;

    @Column(unique = true, length = 6)
    private String roomCode;

    // Pagina dei film popolari TMDB usata per il round: la sceglie il server
    // alla creazione, così entrambi gli utenti vedono gli stessi 10 film
    @Column(name = "movie_page")
    private Integer moviePage;

    // Impostazioni scelte da chi crea la stanza
    @Column(name = "media_type")
    private String mediaType;      // "movie" (predefinito) o "tv"

    @Column(name = "round_source")
    private String source;         // "popular" (predefinito) o "watchlists"

    @Column(name = "genre_id")
    private Integer genreId;       // facoltativo

    @Column(name = "provider_id")
    private Integer providerId;    // facoltativo: piattaforma di streaming

    // Round attuale e i suoi titoli, salvati in JSON: così entrambi vedono la stessa lista
    @Column(name = "current_round")
    private Integer currentRound;

    @Column(name = "round_items", columnDefinition = "TEXT")
    private String roundItems;

    // Titoli già proposti nei round precedenti ("movie:123,movie:456"), per non ripeterli
    @Column(name = "used_keys", columnDefinition = "TEXT")
    private String usedKeys;

    public String mediaTypeOrDefault() {
        return "tv".equals(mediaType) ? "tv" : "movie";
    }

    public int roundOrDefault() {
        return currentRound == null ? 1 : currentRound;
    }

    @Column(name = "user1_finished")
    @Builder.Default
    private Boolean user1Finished = false;

    @Column(name = "user2_finished")
    @Builder.Default
    private Boolean user2Finished = false;

    @OneToMany(mappedBy = "session", cascade = CascadeType.ALL, orphanRemoval = true)
    @Builder.Default
    private List<MatchSwipe> swipes = new java.util.ArrayList<>();

    public enum MatchStatus {
        WAITING,
        ACTIVE,
        COMPLETED,
        CANCELLED
    }
}