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