package com.cinemapp.dto.user;

import java.util.List;

// genreIds: generi TMDB dei film. liked/disliked: titoli nel formato "movie:27205" o "tv:1396".
// providerIds: piattaforme a cui l'utente è abbonato (id TMDB)
public record PreferencesDto(List<Integer> genreIds, List<String> liked, List<String> disliked,
                             List<Integer> providerIds) {
}
