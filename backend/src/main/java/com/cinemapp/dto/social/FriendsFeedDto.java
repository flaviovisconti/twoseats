package com.cinemapp.dto.social;

import java.util.List;

// Una pagina del feed "Amici". following = quante persone segui (0: l'app invita gli amici)
public record FriendsFeedDto(List<FeedPostDto> posts, int following, boolean hasMore) {
}
