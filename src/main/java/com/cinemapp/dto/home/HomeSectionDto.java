package com.cinemapp.dto.home;

import com.cinemapp.dto.media.MediaDto;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

// Una riga della Home da scorrere in orizzontale
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class HomeSectionDto {
    private String key;
    private String title;
    private String subtitle;  // facoltativo: spiega da dove arrivano i titoli
    private Boolean ranked;   // true per la classifica: l'app mostra i numeri 1-10
    private List<MediaDto> items;
}
