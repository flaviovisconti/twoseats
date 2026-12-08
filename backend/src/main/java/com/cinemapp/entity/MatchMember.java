package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.LocalDateTime;
import java.util.UUID;

// Una persona dentro una stanza del Match (chi l'ha creata compresa)
@Entity
@Table(name = "match_members",
       uniqueConstraints = @UniqueConstraint(columnNames = {"session_id", "user_id"}))
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class MatchMember {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "session_id", nullable = false)
    private MatchSession session;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;

    // Ultimo round che ha finito di votare (null = nessuno)
    @Column(name = "finished_round")
    private Integer finishedRound;

    @Column(name = "joined_at", updatable = false)
    private LocalDateTime joinedAt;

    public boolean hasFinished(int round) {
        return finishedRound != null && finishedRound == round;
    }

    @PrePersist
    void onCreate() {
        if (joinedAt == null) joinedAt = LocalDateTime.now();
    }
}
