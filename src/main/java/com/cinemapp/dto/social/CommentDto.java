package com.cinemapp.dto.social;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.UUID;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CommentDto {
    private UUID id;
    private UUID logId;
    private UUID userId;
    private String username;
    private Long avatarVersion;
    private String text;
    private LocalDateTime createdAt;
}
