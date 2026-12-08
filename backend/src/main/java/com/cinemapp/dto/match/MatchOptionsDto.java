package com.cinemapp.dto.match;

import com.cinemapp.dto.media.GenreDto;
import com.cinemapp.dto.media.ProviderDto;

import java.util.List;

// Cosa si può scegliere creando una stanza: generi e piattaforme disponibili in Italia
public record MatchOptionsDto(List<GenreDto> genres, List<ProviderDto> providers) {
}
