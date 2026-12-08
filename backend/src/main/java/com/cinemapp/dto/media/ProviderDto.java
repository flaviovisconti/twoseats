package com.cinemapp.dto.media;

// Una piattaforma (Netflix, Prime Video, ...) con il suo logo TMDB
public record ProviderDto(Long id, String name, String logoPath) {
}
