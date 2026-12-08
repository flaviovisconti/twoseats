package com.cinemapp.dto.user;

import java.util.UUID;

// Utente nei risultati della ricerca persone
public record UserSummaryDto(UUID id, String username, boolean followedByMe, Long avatarVersion) {
}
