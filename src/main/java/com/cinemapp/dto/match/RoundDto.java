package com.cinemapp.dto.match;

import com.cinemapp.dto.media.MediaDto;

import java.util.List;

// I titoli di un round del Match
public record RoundDto(int round, String mediaType, List<MediaDto> items) {
}
