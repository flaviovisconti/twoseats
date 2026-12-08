package com.cinemapp.dto.social;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class FeedPostDto {
    private UUID logId;
    private UUID userId;
    private String username;
    private Long avatarVersion;
    private String tmdbId;
    private String mediaType;
    private String movieTitle;
    private String posterPath;
    private Double rating;
    private String reviewText;
    private LocalDate watchDate;
    private LocalDateTime createdAt;
    private Boolean isRewatch;
    private Boolean hasSpoilers;
    private Long likeCount;
    private Long commentCount;
    private Boolean likedByMe;
    private Boolean byFollowed; // l'autore è qualcuno che segui
    private java.util.List<String> watchedWith; // scelto nel Match con queste persone
}
