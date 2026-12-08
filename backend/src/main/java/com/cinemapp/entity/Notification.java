package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Avviso per un utente: un'azione di un'altra persona (Mi piace, commento, nuovo follower)
// oppure un avviso di TwoSeats (titolo arrivato su un abbonamento, nuova stagione, scelta del Match)
@Entity
@Table(name = "notifications", indexes = @Index(columnList = "recipient_id, created_at"))
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class Notification {

    public enum Type { LIKE, COMMENT, FOLLOW, AVAILABLE, NEW_SEASON, MATCH_PICK }

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "recipient_id", nullable = false)
    private User recipient;

    // Chi ha fatto l'azione; null per gli avvisi di TwoSeats
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "actor_id")
    private User actor;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Type type;

    // Il post coinvolto (Mi piace, commenti, scelta del Match); null negli altri casi
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "log_id")
    private MovieLog log;

    // Titolo coinvolto quando non c'è un post (avvisi di disponibilità e nuove stagioni)
    @Column(name = "tmdb_id")
    private String tmdbId;

    @Column(name = "media_type")
    private String mediaType;

    private String title;

    // Dettaglio da mostrare: la piattaforma ("Netflix") o la stagione ("Stagione 3")
    private String detail;

    @Column(name = "is_read", nullable = false)
    private Boolean read;

    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (read == null) read = false;
    }
}
