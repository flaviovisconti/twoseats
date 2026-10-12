package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.*;
import java.util.UUID;

@Entity
@Table(name = "match_swipes")
@Data @NoArgsConstructor @AllArgsConstructor @Builder
public class MatchSwipe {
    
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "session_id", nullable = false)
    private MatchSession session;
    
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;
    
    @Column(name = "tmdb_id", nullable = false)
    private String tmdbId;
    
    @Column(name = "is_liked", nullable = false)
    private Boolean isLiked;

    // Round a cui appartiene il voto (null = primo round, per i voti salvati prima)
    @Column(name = "round_number")
    private Integer round;
}