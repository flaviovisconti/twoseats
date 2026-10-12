package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Segnalazione di una recensione, di un commento o di un utente, da controllare a mano.
// targetId resta anche se il contenuto viene cancellato, per non perdere la segnalazione
@Entity
@Table(name = "reports", indexes = @Index(columnList = "status, created_at"))
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class Report {

    public enum TargetType { LOG, COMMENT, USER }

    public enum Reason { SPOILER, OFFENSIVE, SPAM, OTHER }

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    // null se chi ha segnalato ha poi cancellato l'account
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "reporter_id")
    private User reporter;

    @Enumerated(EnumType.STRING)
    @Column(name = "target_type", nullable = false)
    private TargetType targetType;

    @Column(name = "target_id", nullable = false)
    private String targetId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Reason reason;

    @Column(columnDefinition = "TEXT")
    private String note;

    // "OPEN" finché qualcuno non la controlla
    @Column(nullable = false)
    private String status;

    @Column(name = "created_at", updatable = false)
    private LocalDateTime createdAt;

    @PrePersist
    void onCreate() {
        if (createdAt == null) createdAt = LocalDateTime.now();
        if (status == null) status = "OPEN";
    }
}
