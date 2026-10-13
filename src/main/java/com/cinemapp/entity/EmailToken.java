package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Link mandati per email: conferma dell'indirizzo e recupero della password.
// Nel database c'è solo l'impronta (SHA-256) del codice: chi legge la tabella non può usare i link
@Entity
@Table(name = "email_tokens", indexes = @Index(columnList = "user_id, purpose, created_at"))
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class EmailToken {

    public enum Purpose { VERIFY, RESET }

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Purpose purpose;

    @Column(name = "token_hash", nullable = false, unique = true)
    private String tokenHash;

    @Column(name = "expires_at", nullable = false)
    private LocalDateTime expiresAt;

    // Ogni link vale una volta sola
    @Column(name = "used_at")
    private LocalDateTime usedAt;

    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
    }
}
