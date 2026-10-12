package com.cinemapp.dto.home;

// Un titolo registrato da più utenti di Cinemapp di recente (risultato di una query raggruppata)
public record CommunityPick(String tmdbId, String mediaType, String title, String posterPath, Long views) {
}
