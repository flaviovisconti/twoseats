package com.cinemapp.dto.home;

import com.cinemapp.dto.media.MediaDto;

import java.util.List;

// Risultati di "Cosa guardo stasera?". hasMore: c'è un'altra pagina da chiedere
public record TonightDto(List<MediaDto> items, int page, boolean hasMore) {
}
