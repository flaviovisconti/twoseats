package com.cinemapp.dto.social;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;
import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class UserProfileDto {
    private UUID userId;
    private String username;
    private Long avatarVersion;
    private Integer filmCount;       // film diversi registrati
    private Integer logCount;        // visioni totali (rewatch compresi)
    private Integer reviewCount;     // log con recensione scritta
    private Double averageRating;    // media dei voti, null se non ci sono voti
    private Long likesReceived;      // somma dei Mi piace ricevuti sui post
    private List<FeedPostDto> posts; // diario, dal più recente
    private List<com.cinemapp.dto.watchlist.WatchlistItemDto> watchlist; // da vedere, dal più recente
    private Long followers;
    private Long following;
    private Boolean followedByMe;
    private ProfileStatsDto stats;
    private Integer compatibility;   // % di gusti in comune con chi guarda (null se pochi titoli in comune)
    private Integer commonTitles;    // titoli votati da entrambi
    private Boolean blockedByMe;     // chi guarda ha bloccato questa persona: diario e lista non si mostrano
}
