package com.cinemapp.dto.media;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

// Dove vedere un titolo in Italia. I dati vengono da JustWatch tramite TMDB:
// l'app deve citarlo e "link" porta alla pagina con tutte le offerte
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class WatchProvidersDto {
    private String link;
    private List<ProviderDto> streaming; // incluso nell'abbonamento
    private List<ProviderDto> rent;      // a noleggio
    private List<ProviderDto> buy;       // in acquisto
}
