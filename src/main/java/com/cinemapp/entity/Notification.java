package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Avviso per un utente: qualcuno ha messo Mi piace, ha commentato o ha iniziato a seguirlo
@Entity
@Table(name = "notifications", indexes = @Index(columnList = "recipient_id, created_at"))
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class Notification {

    public enum Type { LIKE, COMMENT, FOLLOW }

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "recipient_id", nullable = false)
    private User recipient;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "actor_id", nullable = false)
    private User actor;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Type type;

    // Il post coinvolto (Mi piace e commenti); null per i nuovi follower
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "log_id")
    private MovieLog log;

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
